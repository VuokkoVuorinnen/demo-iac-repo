output "vm_name" {
  description = "Virtual machine name."
  value       = var.vm_name
}

output "ssh_host" {
  description = "Host address used to reach the guest over forwarded SSH."
  value       = var.ssh_host
}

output "ssh_port" {
  description = "Forwarded host port mapped to the guest SSH service."
  value       = var.ssh_host_port
}

output "ssh_user" {
  description = "SSH user configured in cloud-init."
  value       = var.ssh_username
}

output "http_url" {
  description = "HTTP URL forwarded to the guest Apache service."
  value       = "http://${var.ssh_host}:${var.http_host_port}/"
}
