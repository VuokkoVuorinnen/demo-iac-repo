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
  description = "Path or URL to an Ubuntu 22.04 cloud image accessible to the VirtualBox provider."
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

variable "ssh_host_port" {
  description = "Host port forwarded to the guest's SSH port."
  type        = number
  default     = 2222
}
