variable "project_id" {
  description = "GCP project ID where the bastion will be created."
  type        = string
}

variable "region" {
  description = "GCP region for the bastion instance."
  type        = string
  default     = "europe-north1"
}

variable "zone" {
  description = "GCP zone for the bastion instance."
  type        = string
  default     = "europe-north1-a"
}

variable "bastion_name" {
  description = "Name of the bastion VM."
  type        = string
  default     = "bastion"
}

variable "machine_type" {
  description = "Machine type for the bastion."
  type        = string
  default     = "e2-small"
}

variable "network_name" {
  description = "VPC network name."
  type        = string
  default     = "mida-prod-gke-vpc"
}

variable "subnetwork_name" {
  description = "Subnet name in var.region (must exist). Required for custom-subnet VPCs; for default VPC with automatic subnets you can set null to omit."
  type        = string
  default     = "mida-prod-gke-subnet"
  nullable    = true
}

variable "allowed_ssh_cidr_blocks" {
  description = "CIDR blocks allowed to SSH to the bastion (port 22). Narrow this for production."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "tags" {
  description = "Network tags applied to the bastion (used by the firewall rule)."
  type        = list(string)
  default     = ["bastion", "ssh"]
}

variable "disk_size_gb" {
  description = "Boot disk size in GB."
  type        = number
  default     = 20
}

variable "boot_disk_type" {
  description = "Boot disk type (e.g. pd-balanced, pd-standard). Balanced/SSD types count toward the regional SSD_TOTAL_GB quota; use pd-standard if that quota is full."
  type        = string
  default     = "pd-balanced"
}

variable "install_postgresql_client" {
  description = "If true, run a startup script on boot to apt-install postgresql-client (psql) when missing."
  type        = bool
  default     = true
}

variable "install_gcloud_cli" {
  description = "If true, startup script apt-installs google-cloud-cli (gcloud) when missing. Widen service_account_scopes and IAM on the bastion SA if gcloud should call GCP APIs."
  type        = bool
  default     = false
}

variable "install_kubectl" {
  description = "If true, startup script installs kubectl (stable release from dl.k8s.io) when missing; uses dpkg architecture (amd64/arm64)."
  type        = bool
  default     = false
}

variable "service_account_scopes" {
  description = "OAuth scopes on the bastion VM. Add https://www.googleapis.com/auth/cloud-platform when using gcloud against GCP APIs from the VM."
  type        = list(string)
  default = [
    "https://www.googleapis.com/auth/logging.write",
    "https://www.googleapis.com/auth/monitoring.write",
  ]
}

variable "bastion_project_iam_roles" {
  description = "IAM roles on var.project_id for the bastion service account. Examples: roles/compute.viewer (GCE list); roles/container.developer (GKE list, kubectl/get-credentials); roles/container.viewer (read-only GKE only)."
  type        = list(string)
  default     = []
}

variable "os_login_enabled" {
  description = "Enable OS Login for SSH key management (recommended)."
  type        = bool
  default     = true
}

variable "create_firewall_rule" {
  description = "Whether to create a firewall rule for SSH. Set false if you manage SSH elsewhere."
  type        = bool
  default     = true
}

variable "ssh_source_ranges" {
  description = "CIDR ranges for the firewall rule source (often same as allowed_ssh_cidr_blocks)."
  type        = list(string)
  default     = null
}
