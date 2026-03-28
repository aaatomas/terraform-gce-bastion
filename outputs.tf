output "bastion_instance_name" {
  description = "Name of the bastion Compute Engine instance."
  value       = google_compute_instance.bastion.name
}

output "bastion_internal_ip" {
  description = "Private IP of the bastion."
  value       = google_compute_instance.bastion.network_interface[0].network_ip
}

output "bastion_external_ip" {
  description = "Public IP of the bastion."
  value       = google_compute_instance.bastion.network_interface[0].access_config[0].nat_ip
}

output "bastion_zone" {
  description = "Zone of the bastion."
  value       = var.zone
}

output "bastion_service_account_email" {
  description = "Service account attached to the bastion."
  value       = google_service_account.bastion.email
}

output "ssh_via_os_login" {
  description = "Example SSH using gcloud (OS Login)."
  value       = "gcloud compute ssh ${google_compute_instance.bastion.name} --zone=${var.zone} --project=${var.project_id}"
}
