provider "google" {
  project = var.project_id
  region  = var.region
}

locals {
  ssh_source_ranges = coalescelist(var.ssh_source_ranges, var.allowed_ssh_cidr_blocks)

  # Single startup-script key: optional dev tools (PostgreSQL client, Google Cloud CLI, kubectl).
  bastion_startup_script = trimspace(<<-EOF
%{if var.install_postgresql_client || var.install_gcloud_cli || var.install_kubectl~}
#!/bin/bash
set -euo pipefail
%{if var.install_postgresql_client~}
if ! command -v psql >/dev/null 2>&1; then
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq
  apt-get install -y -qq postgresql-client
fi
%{endif~}
%{if var.install_gcloud_cli~}
if ! command -v gcloud >/dev/null 2>&1; then
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq
  apt-get install -y -qq apt-transport-https ca-certificates gnupg curl
  curl -fsSL https://packages.cloud.google.com/apt/doc/apt-key.gpg | gpg --dearmor -o /usr/share/keyrings/cloudgoogle-signing-key.gpg
  echo "deb [signed-by=/usr/share/keyrings/cloudgoogle-signing-key.gpg] https://packages.cloud.google.com/apt cloud-sdk main" > /etc/apt/sources.list.d/google-cloud-sdk.list
  apt-get update -qq
  apt-get install -y -qq google-cloud-cli
fi
%{endif~}
%{if var.install_kubectl~}
if ! command -v kubectl >/dev/null 2>&1; then
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq
  apt-get install -y -qq curl
  KVER=$(curl -fsSL https://dl.k8s.io/release/stable.txt | tr -d '\n\r')
  ARCH=$(dpkg --print-architecture)
  TMP=$(mktemp)
  curl -fsSL "https://dl.k8s.io/release/$${KVER}/bin/linux/$${ARCH}/kubectl" -o "$TMP"
  install -o root -g root -m 0755 "$TMP" /usr/local/bin/kubectl
  rm -f "$TMP"
fi
%{endif~}
%{endif~}
EOF
  )
}

resource "google_compute_firewall" "bastion_ssh" {
  count   = var.create_firewall_rule ? 1 : 0
  name    = "${var.bastion_name}-allow-ssh"
  network = var.network_name

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  source_ranges = local.ssh_source_ranges
  target_tags   = var.tags
}

resource "google_compute_instance" "bastion" {
  name         = var.bastion_name
  machine_type = var.machine_type
  zone         = var.zone

  tags = var.tags

  boot_disk {
    initialize_params {
      image = "family/debian-12"
      size  = var.disk_size_gb
      type  = var.boot_disk_type
    }
  }

  network_interface {
    network    = var.network_name
    subnetwork = var.subnetwork_name

    access_config {
      # Ephemeral public IP for bastion access
    }
  }

  metadata = merge(
    var.os_login_enabled ? { enable-oslogin = "TRUE" } : {},
    local.bastion_startup_script != "" ? { startup-script = local.bastion_startup_script } : {},
  )

  shielded_instance_config {
    enable_secure_boot          = true
    enable_vtpm                 = true
    enable_integrity_monitoring = true
  }

  service_account {
    email  = google_service_account.bastion.email
    scopes = var.service_account_scopes
  }

  lifecycle {
    ignore_changes = [metadata["ssh-keys"]]
  }
}

resource "google_service_account" "bastion" {
  account_id   = replace("${var.bastion_name}-sa", "_", "-")
  display_name = "Bastion host ${var.bastion_name}"
}

resource "google_project_iam_member" "bastion_sa_project" {
  for_each = toset(var.bastion_project_iam_roles)

  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.bastion.email}"
}
