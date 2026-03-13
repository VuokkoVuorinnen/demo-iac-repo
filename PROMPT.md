Create a small Infrastructure-as-Code demo repository that automatically deploys a LAMP stack on a single VM.

Requirements:

Goal
----
The repository must demonstrate a fully automated server deployment using:

Terraform (provisioning)
Ansible (configuration)

The deployment should install a LAMP stack:
- Ubuntu Server
- Apache
- MariaDB
- PHP
- basic firewall setup

Environment
-----------
The VM must run locally using VirtualBox so that the project works on both Windows and Linux machines.

Design
------
The repository should contain:

terraform/
    main.tf
    variables.tf
    outputs.tf

ansible/
    playbook.yml
    roles/
        lamp/
            tasks/main.yml
            handlers/main.yml
            templates/

scripts/
    deploy.sh
    destroy.sh

README.md

Terraform responsibilities
--------------------------
Terraform should:

- create a VirtualBox VM
- allocate 2 CPU
- allocate 2 GB RAM
- attach an Ubuntu 22.04 ISO or base image
- configure NAT networking
- expose SSH

Terraform should output the VM IP.

Ansible responsibilities
------------------------
Ansible should:

- connect via SSH
- install packages:
    apache2
    mariadb-server
    php
    php-mysql

- start and enable services
- deploy a simple test index.php page
- configure UFW firewall:
    allow ssh
    allow http

Automation flow
---------------
Running one command should:

1) create the VM via Terraform
2) wait until SSH is available
3) run the Ansible playbook

Example commands:

./scripts/deploy.sh
./scripts/destroy.sh

Cross platform
--------------
The setup must work on:

Linux
Windows (WSL)

Avoid OS-specific dependencies.

README
------
Include a README explaining:

- prerequisites
- how to install Terraform and Ansible
- how to run the deployment
- how to destroy the VM
- architecture explanation

Keep the project simple and educational.
