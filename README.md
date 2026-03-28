# terraform-gce-bastion

Terraform configuration for a small [Google Compute Engine](https://cloud.google.com/compute/docs) bastion host on an existing VPC. The VM gets an ephemeral public IP, optional OS Login, a dedicated service account, and (by default) a firewall rule allowing SSH from configurable CIDR blocks.

## Prerequisites

- [Terraform](https://www.terraform.io/downloads) `>= 1.3.0`
- [Google Cloud CLI](https://cloud.google.com/sdk/docs/install) (`gcloud`) configured with credentials that can create Compute Engine resources and IAM service accounts
- APIs enabled in the target project (typically **Compute Engine API**; enable others if your org requires them)
- An existing network (default VPC is fine) and subnet in the chosen region if you use a custom `subnetwork_name`

## Usage

### 1. Configure variables

Copy the example variables file and edit values for your project and network.

```bash
cp terraform.tfvars.example terraform.tfvars
```

### 2. Plan and apply

For a quick interactive run, `terraform apply` will show a plan and prompt for approval (it may re-plan at apply time).

For a **saved plan**—so apply uses exactly what you reviewed and does not silently pick up new state—use:

```bash
terraform init
terraform plan -out=tfplan
terraform apply tfplan
```

Remove or git-ignore `tfplan` after a successful apply; it can contain sensitive values in resource changes.

### 3. SSH with OS Login (default)

With `os_login_enabled` left at `true` (default), SSH uses **[OS Login](https://cloud.google.com/compute/docs/oslogin)**: keys are attached to your **Google user**, not to classic instance `ssh-keys` metadata.

**IAM on the project** — your Google account needs **Compute OS Login** (`roles/compute.osLogin`) to sign in, or **Compute OS Admin Login** (`roles/compute.osAdminLogin`) if you need `sudo`. Your organization may require additional roles (for example **Viewer** or other Compute roles) for `gcloud compute ssh` to work.

**Register your public key** with OS Login (one-time per key). Example:

```bash
gcloud compute os-login ssh-keys add --key-file ~/.ssh/id_ed25519.pub
```

You can also manage keys in the Cloud Console under your user’s OS Login / SSH keys, depending on how your org configures access.

**Connect** — use the `ssh_via_os_login` output after `terraform apply`, or:

```bash
gcloud compute ssh <bastion_name> --zone=<zone> --project=<project_id>
```

`gcloud` picks the right Linux username for your OS Login identity; you do not pass `user@` here.

**Optional: plain `ssh user@external_ip`** — the Linux username is **not** a fixed image default. Look it up with:

```bash
gcloud compute os-login describe-profile
```

Use the `username` from `posixAccounts`, then e.g. `ssh -i ~/.ssh/id_ed25519 <username>@<bastion_external_ip>`.

### 4. GKE and `kubectl` (optional)

Use this when the bastion should drive **[GKE](https://cloud.google.com/kubernetes-engine/docs)** with **`gcloud`** and **`kubectl`**.

**Terraform**

- Set **`install_gcloud_cli`** and **`install_kubectl`** to `true`.
- Set **`service_account_scopes`** to include `https://www.googleapis.com/auth/cloud-platform` if APIs are called from the VM.
- Add **`roles/container.developer`** (or **`roles/container.viewer`** for read-only GKE) to **`bastion_project_iam_roles`** on the project. `roles/compute.viewer` does **not** include `container.clusters.list`; without a container role, `gcloud container clusters list` returns 403.

Apply, then **restart** the VM if you changed startup scripts.

**On the bastion**

```bash
gcloud config set project <project_id>
```

Merge credentials into `~/.kube/config` (use **one** line; replace cluster name and location):

```bash
gcloud container clusters get-credentials CLUSTER_NAME --region europe-north1
# zonal example:  gcloud container clusters get-credentials CLUSTER_NAME --zone europe-north1-a
```

**`gke-gcloud-auth-plugin`**

Current GKE kubeconfig uses an **exec plugin** for authentication. If `kubectl` warns that **`gke-gcloud-auth-plugin`** is missing, install it on the bastion (Debian, after `google-cloud-cli` from the same Google apt repo):

```bash
sudo apt-get update
sudo apt-get install -y google-cloud-sdk-gke-gcloud-auth-plugin
```

Ensure **`USE_GKE_GDCLOUD_AUTH_PLUGIN=True`** is set in your environment (new `gcloud`/kubectl installs often expect this; add it to `~/.bashrc` if needed). See [Google’s kubectl access guide](https://cloud.google.com/kubernetes-engine/docs/how-to/cluster-access-for-kubectl#install_plugin).

Then:

```bash
kubectl cluster-info
kubectl get nodes
```

**Networking**

- **Authorized networks** on the cluster must allow the path from the bastion to the control plane (often the bastion’s egress IP or your private network design).
- **Private clusters** need a VPC path to the **private** endpoint; credentials alone are not enough if the API is unreachable.

## Destroy

From the same directory and `terraform.tfvars`, tear down everything Terraform created:

```bash
terraform destroy
```

To use a saved destroy plan (same benefits as apply: apply exactly what you reviewed):

```bash
terraform plan -destroy -out=tfdestroy
terraform apply tfdestroy
```

Treat `tfdestroy` like `tfplan`: remove or git-ignore it after use; it may contain sensitive diffs.

## Main variables

| Variable | Description |
|----------|-------------|
| `project_id` | GCP project (required). |
| `region` / `zone` | Where the instance runs (defaults: `europe-north1` / `europe-north1-a`). |
| `bastion_name` | VM name (default `bastion`). |
| `network_name` / `subnetwork_name` | VPC; `subnetwork_name` defaults to region default when unset. |
| `allowed_ssh_cidr_blocks` | CIDRs allowed on port 22 when the module creates the firewall rule. |
| `create_firewall_rule` | Set `false` if SSH is controlled by other rules. |
| `install_postgresql_client` | Startup script installs Debian `postgresql-client` (`psql`) if absent (default `true`). |
| `install_gcloud_cli` | Startup script installs `google-cloud-cli` if absent (default `false`). |
| `install_kubectl` | Startup script installs stable `kubectl` from `dl.k8s.io` if absent (default `false`). |
| `service_account_scopes` | VM OAuth scopes; add `https://www.googleapis.com/auth/cloud-platform` if `gcloud` should call GCP APIs from the bastion (tighten with custom scopes if you prefer). |
| `bastion_project_iam_roles` | Project IAM for the bastion SA. Examples: `roles/compute.viewer` (GCE); `roles/container.developer` (GKE + typical `kubectl`). For list-only GKE: `roles/container.viewer`. |
| `os_login_enabled` | Sets instance metadata for OS Login (recommended). |
| `machine_type`, `disk_size_gb`, `boot_disk_type`, `tags` | Sizing, boot disk (`pd-standard` avoids regional **SSD_TOTAL_GB** quota used by `pd-balanced`), and firewall/VM tags. |

See `variables.tf` for full descriptions and defaults.

If you add or change **`startup-script`** pieces (`install_postgresql_client`, `install_gcloud_cli`, `install_kubectl`) on an **already running** VM, run a **stop/start** or **reset** so GCE runs the script again.

On the bastion, `gcloud` uses the **VM’s service account** via the metadata server. After install, run `gcloud config set project <id>`. You need **`service_account_scopes`** that allow the API (often `cloud-platform`) **and** **`bastion_project_iam_roles`** on that service account—scopes do not grant permissions; IAM does (e.g. `compute.instances.list` comes from `roles/compute.viewer` or broader).

## Outputs

- `bastion_external_ip`, `bastion_internal_ip`, `bastion_zone`
- `bastion_instance_name`, `bastion_service_account_email`
- `ssh_via_os_login` — example `gcloud compute ssh` command

## Security notes

- Restrict `allowed_ssh_cidr_blocks` (or `ssh_source_ranges`) to trusted IPs; avoid `0.0.0.0/0` in production.
- The bastion uses Debian 12, shielded VM options, and a dedicated service account; default scopes are logging and monitoring only until you widen them for `gcloud` on the VM.
- SSH keys in instance metadata are ignored on lifecycle updates via `ignore_changes` on `metadata["ssh-keys"]`; prefer OS Login for key management.
