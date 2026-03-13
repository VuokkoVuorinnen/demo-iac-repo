# AI Generation Disclosure

This repository is intended for academic use and should be treated as **AI-generated work**.

- The project brief was provided in [`PROMPT.md`](PROMPT.md).
- The repository content was produced with the assistance of an AI coding system.
- This notice is included deliberately for thesis transparency and reproducibility.

# LAMP Stack IaC Demo

This project demonstrates a small Infrastructure-as-Code workflow that provisions and configures a single local virtual machine running a LAMP stack:

- **OpenTofu** provisions the VM in VirtualBox
- **Ansible** configures the server
- **Shell scripts** orchestrate deployment and teardown

The target stack is:

- Ubuntu Server 22.04
- Apache
- MariaDB
- PHP
- UFW firewall with SSH and HTTP allowed

The repository is designed as a simple, educational example that works on Linux and on Windows through WSL, while using VirtualBox as the local hypervisor.

# Repository Layout

```text
terraform/
    main.tf
    variables.tf
    outputs.tf
    cloud-init.yaml.tftpl

ansible/
    playbook.yml
    inventory/
        hosts.ini
    roles/
        lamp/
            tasks/main.yml
            handlers/main.yml
            templates/

scripts/
    deploy.sh
    destroy.sh
```

# Architecture Overview

The automation flow is intentionally straightforward:

1. OpenTofu creates a VirtualBox VM with 2 vCPU, 2 GB RAM, NAT networking, and a forwarded SSH port.
2. Cloud-init provisions the SSH user and authorized key inside the guest.
3. OpenTofu outputs the host and port needed for SSH access.
4. The deployment script waits for SSH to become reachable and writes a temporary Ansible inventory file.
5. Ansible installs/configures Apache, MariaDB, PHP, firewall rules, and a simple `index.php` test page.

This separation keeps provisioning concerns in OpenTofu and server configuration in Ansible.

# Prerequisites

Install the following before running the project:

- VirtualBox
- OpenTofu
- Ansible
- Bash shell environment
- SSH client
- Ubuntu Server 22.04 cloud image file or URL usable by the VirtualBox provider
- SSH key pair for guest access

For Windows users, the expected setup is:

- Windows + WSL
- VirtualBox installed on the host
- OpenTofu, Ansible, Bash, and SSH available from WSL

# Tool Installation

Use the official installation instructions for your platform:

- OpenTofu: <https://opentofu.org/docs/intro/install/>
- Ansible: <https://docs.ansible.com/ansible/latest/installation_guide/intro_installation.html>
- VirtualBox: <https://www.virtualbox.org/wiki/Downloads>

# Deployment

Export the required variables first:

```bash
export TF_VAR_base_image="/absolute/path/to/ubuntu-22.04-server-cloudimg-amd64.img"
export TF_VAR_ssh_public_key="$(cat ~/.ssh/id_ed25519.pub)"
export SSH_PRIVATE_KEY_PATH="$HOME/.ssh/id_ed25519"
```

Run the full deployment with:

```bash
./scripts/deploy.sh
```

The expected flow is:

1. Create the VM through OpenTofu
2. Wait for SSH availability on `127.0.0.1:<forwarded-port>`
3. Generate `ansible/inventory/hosts.ini`
4. Run the Ansible playbook

After deployment, OpenTofu outputs the SSH connection details. This demo keeps networking simple by relying on NAT plus SSH forwarding, so browser access may require an additional VirtualBox port-forward if you want direct host-to-guest HTTP access.

# Destruction

Tear the environment down with:

```bash
./scripts/destroy.sh
```

This should remove the VirtualBox VM and any OpenTofu-managed infrastructure state for the demo environment.

# Ansible Responsibilities

The Ansible side of the project is expected to:

- connect through SSH
- install:
  - `apache2`
  - `mariadb-server`
  - `php`
  - `php-mysql`
  - `ufw`
- enable and start required services
- deploy a simple PHP test page
- configure UFW to allow:
  - SSH
  - HTTP

# OpenTofu Responsibilities

The OpenTofu side of the project is expected to:

- create a VirtualBox VM
- allocate 2 CPU
- allocate 2 GB RAM
- attach an Ubuntu 22.04 base image
- configure NAT networking
- expose SSH through a host port-forward
- output the SSH host and port used by Ansible

# Cross-Platform Notes

The goal is to keep the repository portable across:

- Linux
- Windows via WSL

To support that, the project should avoid host-specific scripting assumptions and keep orchestration logic in simple shell scripts.

The only machine-specific inputs are the cloud image path and SSH key paths, both provided through environment variables.

# Educational Scope

This repository is intentionally small. It is meant to demonstrate:

- infrastructure provisioning with OpenTofu
- post-provisioning configuration with Ansible
- a reproducible local deployment workflow
- the boundary between provisioning and configuration management

It is not intended to be production-grade infrastructure.

# Thesis Transparency Note

If this repository is cited, submitted, or analyzed as part of a thesis, the AI-assisted origin should remain visible. The disclosure at the top of this file is included for that purpose and should not be removed without replacing it with an equivalent transparency statement.
