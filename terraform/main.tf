terraform {
  required_version = ">= 1.5.0"
}

# The historical VirtualBox Terraform/OpenTofu providers are brittle with
# current VirtualBox and Ubuntu cloud images. This demo keeps OpenTofu as the
# lifecycle orchestrator, while small shell scripts perform the concrete
# VBoxManage operations in a transparent and easy-to-debug way.
resource "terraform_data" "lamp_vm" {
  triggers_replace = [
    var.vm_name,
    var.base_image,
    var.vm_cpus,
    var.vm_memory,
    var.ssh_host,
    var.ssh_host_bind,
    var.ssh_host_port,
    var.http_host_port,
    var.ssh_username,
    var.ssh_public_key,
  ]

  input = {
    vm_name          = var.vm_name
    base_image       = var.base_image
    vm_cpus          = var.vm_cpus
    vm_memory        = var.vm_memory
    ssh_host         = var.ssh_host
    ssh_host_bind    = var.ssh_host_bind
    ssh_host_port    = var.ssh_host_port
    http_host_port   = var.http_host_port
    ssh_username     = var.ssh_username
    ssh_public_key   = var.ssh_public_key
    work_dir         = "${path.module}/.virtualbox"
    provision_script = "${path.module}/../scripts/vbox-provision.sh"
    destroy_script   = "${path.module}/../scripts/vbox-destroy.sh"
  }

  provisioner "local-exec" {
    command = self.input.provision_script
    environment = {
      VM_NAME        = self.input.vm_name
      BASE_IMAGE     = self.input.base_image
      VM_CPUS        = tostring(self.input.vm_cpus)
      VM_MEMORY      = tostring(self.input.vm_memory)
      SSH_HOST_BIND  = self.input.ssh_host_bind
      SSH_HOST_PORT  = tostring(self.input.ssh_host_port)
      HTTP_HOST_PORT = tostring(self.input.http_host_port)
      SSH_USERNAME   = self.input.ssh_username
      SSH_PUBLIC_KEY = self.input.ssh_public_key
      WORK_DIR       = self.input.work_dir
    }
  }

  provisioner "local-exec" {
    when    = destroy
    command = self.input.destroy_script
    environment = {
      VM_NAME  = self.input.vm_name
      WORK_DIR = self.input.work_dir
    }
  }
}
