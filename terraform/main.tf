terraform {
  required_version = ">= 1.5.0"

  required_providers {
    virtualbox = {
      source  = "registry.terraform.io/terra-farm/virtualbox"
      version = "= 0.2.2-alpha.1"
    }
  }
}

provider "virtualbox" {}

resource "virtualbox_vm" "lamp" {
  name   = var.vm_name
  image  = var.base_image
  cpus   = var.vm_cpus
  memory = tostring(var.vm_memory)

  network_adapter {
    type           = "nat"
    host_interface = ""
  }

  user_data = templatefile("${path.module}/cloud-init.yaml.tftpl", {
    ssh_username = var.ssh_username
    ssh_pubkey   = var.ssh_public_key
    vm_hostname  = var.vm_name
  })
}

resource "terraform_data" "ssh_natpf" {
  triggers_replace = [
    virtualbox_vm.lamp.name,
    tostring(var.ssh_host_port),
  ]

  provisioner "local-exec" {
    command = <<-EOT
      VBoxManage controlvm "${virtualbox_vm.lamp.name}" natpf1 delete guestssh >/dev/null 2>&1 || true
      VBoxManage controlvm "${virtualbox_vm.lamp.name}" natpf1 "guestssh,tcp,127.0.0.1,${var.ssh_host_port},,22"
    EOT
  }
}
