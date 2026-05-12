# LAMP Stack IaC Demo

## AI Generation Disclosure

This repository is a small academic/demo Infrastructure-as-Code reference project. It was created and revised with assistance from an AI coding system, based on the brief in [`PROMPT.md`](PROMPT.md). Keep this disclosure visible if the repository is reused, cited, submitted, or analyzed.

This is not production infrastructure. It is intentionally small, local, verbose, and optimized for learning how provisioning and configuration management fit together.

## What It Builds

Running one command creates a local VirtualBox VM and configures a LAMP stack:

- Ubuntu 24.04 LTS guest from the HashiCorp Cloud Vagrant box `cloud-image/ubuntu-24.04`
- Apache
- MariaDB
- PHP
- UFW with SSH and HTTP allowed

OpenTofu owns the lifecycle. Shell scripts call `VBoxManage` for the VirtualBox details. Ansible configures the operating system after SSH becomes available.

## Quick Start

Install the host tools first:

```bash
sudo apt update
sudo apt install -y virtualbox virtualbox-dkms opentofu ansible xorriso curl openssh-client
```

If Secure Boot is enabled, Ubuntu may require you to enroll the DKMS module signing key before VirtualBox can start VMs:

```bash
sudo update-secureboot-policy --enroll-key
sudo reboot
```

After reboot, follow the blue MOK enrollment screen. Then run:

```bash
sudo modprobe vboxdrv
./scripts/deploy.sh
```

That is the default path. `deploy.sh` will:

- use `~/.ssh/id_ed25519` if it exists, or create a demo-only key under `.demo-ssh/`
- download the Ubuntu 24.04 VirtualBox Vagrant box into `.cache/` if no image path is supplied
- create and start the VM
- wait for SSH on `127.0.0.1:2222`
- expose Apache on `http://127.0.0.1:8080/`
- run the Ansible LAMP playbook

## Inputs And Overrides

The zero-config path downloads the currently pinned AMD64 box:

```text
https://vagrantcloud.com/cloud-image/boxes/ubuntu-24.04/versions/20260323.0.0/providers/virtualbox/amd64/vagrant.box
```

The box comes from the HCP Vagrant Registry page:

```text
https://portal.cloud.hashicorp.com/vagrant/discover/cloud-image/ubuntu-24.04
```

To use a box file you already downloaded:

```bash
export TF_VAR_base_image="/absolute/path/to/vagrant.box"
./scripts/deploy.sh
```

To use a different box URL while keeping automatic download:

```bash
export VAGRANT_BOX_URL="https://vagrantcloud.com/cloud-image/boxes/ubuntu-24.04/versions/<version>/providers/virtualbox/amd64/vagrant.box"
./scripts/deploy.sh
```

To use your own SSH key:

```bash
export SSH_PRIVATE_KEY_PATH="$HOME/.ssh/id_ed25519"
export TF_VAR_ssh_public_key="$(cat "$HOME/.ssh/id_ed25519.pub")"
./scripts/deploy.sh
```

Useful OpenTofu overrides:

```bash
export TF_VAR_vm_name="lamp-demo"
export TF_VAR_vm_cpus=2
export TF_VAR_vm_memory=2048
export TF_VAR_ssh_host_port=2222
export TF_VAR_http_host_port=8080
```

## WSL Notes

This project can be run from WSL when VirtualBox is installed on Windows, but SSH forwarding needs one extra detail.

VirtualBox opens the forwarded ports on the Windows host. Inside WSL, `127.0.0.1` points at WSL itself, not always at the Windows host. If the deploy script tried to SSH to `127.0.0.1:2222` from WSL, the VM could be running correctly while SSH still timed out.

`deploy.sh` handles this automatically:

- detects WSL
- reads the Windows host IP from `/etc/resolv.conf`
- tells OpenTofu/Ansible to connect to that Windows host IP
- configures VirtualBox NAT forwarding to listen on all Windows host interfaces

In the deploy output, WSL users should see a line like:

```text
Detected WSL; SSH will connect through Windows host <ip-address>.
```

The final SSH command will use that detected host address instead of `127.0.0.1`.

## Destroy

Remove the VM and generated Ansible inventory:

```bash
./scripts/destroy.sh
```

The runtime VM workspace lives under `terraform/.virtualbox/` and is ignored by Git. The downloaded box cache lives under `.cache/` and is also ignored.

## Architecture

The flow is deliberately explicit:

1. `scripts/deploy.sh` checks required tools and host readiness.
2. `deploy.sh` chooses or creates SSH credentials and downloads the Vagrant box when needed.
3. OpenTofu applies `terraform/main.tf`.
4. `terraform_data.lamp_vm` runs `scripts/vbox-provision.sh`.
5. `vbox-provision.sh` extracts the `.box`, imports `box.ovf`, attaches a NoCloud seed ISO, configures NAT SSH forwarding, and starts the VM headless.
6. `deploy.sh` writes `ansible/inventory/hosts.ini`.
7. `deploy.sh` polls SSH until cloud-init has created the user and installed the key.
8. Ansible applies `ansible/playbook.yml`.

The NoCloud seed ISO is important: it injects the SSH user and key without requiring Vagrant itself.

## Repository Layout

```text
terraform/
    main.tf
    variables.tf
    outputs.tf

ansible/
    playbook.yml
    roles/lamp/

scripts/
    deploy.sh
    destroy.sh
    vbox-provision.sh
    vbox-destroy.sh
```

## Troubleshooting

`/dev/vboxdrv does not exist`

The VirtualBox kernel driver is not loaded. Install/fix `virtualbox-dkms`, enroll the MOK key if Secure Boot is enabled, reboot, then run `sudo modprobe vboxdrv`.

`Key was rejected by service`

Secure Boot blocked the VirtualBox kernel module. Enroll the DKMS MOK key with `sudo update-secureboot-policy --enroll-key`, reboot, and confirm enrollment in the blue MOK screen.

`machine already exists`

A stale VM named `lamp-demo` exists. Run `./scripts/destroy.sh`. If OpenTofu state is already gone, remove it manually with `VBoxManage unregistervm lamp-demo --delete`.

SSH timeout

Watch the VirtualBox console for the VM and give cloud-init time to finish. The deploy script prints each SSH probe. Confirm the forward exists with `VBoxManage showvminfo lamp-demo --machinereadable | grep natpf`.

When running from WSL with VirtualBox installed on Windows, SSH cannot always use `127.0.0.1` because that address points at WSL, while VirtualBox is listening on the Windows host. `deploy.sh` detects WSL automatically, configures the VirtualBox SSH forward to listen on all Windows host interfaces, and connects through the Windows host IP from `/etc/resolv.conf`.

Ansible package failures

The guest needs outbound network access through VirtualBox NAT. Check host connectivity and confirm the guest can resolve package mirrors.

## References

- HCP Vagrant Registry box: <https://portal.cloud.hashicorp.com/vagrant/discover/cloud-image/ubuntu-24.04>
- Vagrant Cloud API queried during this update: <https://vagrantcloud.com/api/v2/vagrant/cloud-image/ubuntu-24.04>
- OpenTofu: <https://opentofu.org/docs/intro/install/>
- Ansible: <https://docs.ansible.com/ansible/latest/installation_guide/intro_installation.html>
- VirtualBox: <https://www.virtualbox.org/wiki/Downloads>
