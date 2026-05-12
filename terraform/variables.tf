variable "vm_name" {
  description = "Name of the VirtualBox VM."
  type        = string
  default     = "lamp-demo"
}

variable "vm_cpus" {
  description = "Number of virtual CPUs to assign."
  type        = number
  default     = 2
}

variable "vm_memory" {
  description = "Memory assigned to the VM in MB."
  type        = number
  default     = 2048
}

variable "base_image" {
  description = "Path to a VirtualBox Vagrant .box archive for Ubuntu 24.04. deploy.sh downloads cloud-image/ubuntu-24.04 by default when this is unset."
  type        = string
}

variable "ssh_username" {
  description = "User Ansible will use to connect to the guest."
  type        = string
  default     = "ubuntu"
}

variable "ssh_public_key" {
  description = "SSH public key installed for the SSH user via cloud-init."
  type        = string
}

variable "ssh_host" {
  description = "Host address Ansible/SSH should connect to for the forwarded guest SSH port."
  type        = string
  default     = "127.0.0.1"
}

variable "ssh_host_bind" {
  description = "Host address VirtualBox NAT should bind for the forwarded guest SSH port. Use an empty string to bind all host interfaces."
  type        = string
  default     = "127.0.0.1"
}

variable "ssh_host_port" {
  description = "Host port forwarded to the guest's SSH port."
  type        = number
  default     = 2222
}

variable "http_host_port" {
  description = "Host port forwarded to the guest's HTTP port."
  type        = number
  default     = 8080
}
