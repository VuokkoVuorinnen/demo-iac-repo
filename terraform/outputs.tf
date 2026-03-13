output "vm_name" {
  description = "Virtual machine name."
  value       = virtualbox_vm.lamp.name
}

output "ssh_host" {
  description = "Host address used to reach the guest over forwarded SSH."
  value       = "127.0.0.1"
}

output "ssh_port" {
  description = "Forwarded host port mapped to the guest SSH service."
  value       = var.ssh_host_port
}

output "ssh_user" {
  description = "SSH user configured in cloud-init."
  value       = var.ssh_username
}
