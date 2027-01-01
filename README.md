# DNS Server Infrastructure-as-Code

This repository implements a complete infrastructure-as-code solution for provisioning and managing DNS servers using Terraform, Ansible, and Gitea Actions.

## Overview

This repository provisions and configures Ubuntu 24.04 virtual machines on LXD using Terraform with a reusable `lxd-vm` module. It configures VMs with cloud-init for automated setup and deploys DNS services via Ansible playbooks. The infrastructure supports both primary (dns01) and secondary (dns02) DNS servers with BIND9 configuration.

![Stork Server](images/stork-server01.png)

## Folder Architecture

```
.
├── .gitea/                    # Gitea Actions workflows
│   └── workflows/
│       ├── terraform-check.yml         # fmt + validate + tflint (PR trigger)
│       ├── terraform-plan.yml          # plan only (manual trigger)
│       ├── terraform-apply.yml         # apply (manual trigger)
│       ├── terraform-destroy.yml       # destroy with confirmation gate (manual trigger)
│       ├── ansible-check.yml           # lint + syntax check (PR trigger)
│       └── ansible-deploy.yml          # run playbook against VM (manual trigger)
├── terraform/
│   ├── env/
│   │   └── dns/                        # DNS environment configuration
│   │       ├── backend.tf              # S3 backend — empty config, filled at init
│   │       ├── main.tf                 # Calls lxd-vm module
│   │       ├── variables.tf            # All input variables for this environment
│   │       ├── outputs.tf              # VM name, IP, MAC, SSH command
│   │       ├── dns01.tfvars            # Per-VM resource config (committed, no secrets)
│   │       └── dns02.tfvars            # Per-VM resource config (committed, no secrets)
│   └── modules/
│       └── lxd-vm/                     # Local module for VM provisioning
│           ├── main.tf
│           ├── variables.tf
│           ├── outputs.tf
│           └── cloud-init/
│               └── user-data.yaml      # Cloud-init template for VM setup
├── ansible/
│   ├── inventory.yml                   # Dynamic inventory via VM_IP env var
│   ├── playbook.yml                    # Entry playbook: local roles + Galaxy roles
│   ├── requirements.yml                # Galaxy roles sourced from self-hosted Gitea
│   └── roles/                          # Local roles (not managed by Galaxy)
│       ├── bind9_install/
│       │   └── tasks/main.yml          # BIND9 installation tasks
│       └── stork_agent/
│           └── tasks/main.yml          # Stork agent installation tasks
├── ansible/playbooks/                  # DNS-specific playbooks
│   ├── dns_install.yml                 # Install BIND9 on dns02
│   └── stork_agent.yml                 # Deploy Stork agent
└── .gitignore
```

## Current Workflow Diagram

```
Developer
    │
    ▼
Gitea Actions (PR)
    │
    ▼
terraform-check + ansible-check
    │
    ▼
Merge to main
    │
    ▼
Manual Trigger: terraform-apply
    │
    ▼
VM Created on LXD with cloud-init
    │
    ▼
Manual Trigger: ansible-deploy
    │
    ▼
Ansible roles applied (BIND9, Stork agent)
```

## Current GHA Deployment Steps

1. **terraform-check.yml** - Terraform lint & validate (PR trigger)
2. **terraform-plan.yml** - Terraform plan (manual trigger) 
3. **terraform-apply.yml** - Terraform apply (manual trigger)
4. **terraform-destroy.yml** - Terraform destroy (manual trigger)
5. **ansible-check.yml** - Ansible lint & syntax check (PR trigger)
6. **ansible-deploy.yml** - Ansible deploy (manual trigger)

## Secrets Used

### OpenBao Vault Strategy (Default)
- `VAULT_ADDR` - OpenBao server address
- `VAULT_ROLE_ID` - AppRole Role ID for CI login  
- `VAULT_SECRET_ID` - AppRole Secret ID for CI login
- `homelab/data/lxd` - LXD connection details (`address`, `client_cert`, `client_key`, `trust_password`)
- `homelab/data/seaweed` - Seaweed/S3 credentials (`endpoint`, `access_key`, `secret_key`)
- `homelab/data/ansible` - Ansible SSH keys (`ssh_public_key`, `ssh_private_key`)

### Gitea Org Secrets Strategy (Alternate)
- `LXD_ADDRESS` - LXD API host
- `LXD_CLIENT_CERT` - TLS client certificate (PEM)  
- `LXD_CLIENT_KEY` - TLS client key (PEM)
- `S3_ENDPOINT` - Seaweed S3 API URL
- `S3_ACCESS_KEY` - Seaweed access key
- `S3_SECRET_KEY` - Seaweed secret key
- `ANSIBLE_SSH_PUBLIC_KEY` - Injected into VM via cloud-init
- `ANSIBLE_SSH_PRIVATE_KEY` - Used by runner to SSH into VM

## DNS Infrastructure

This repository manages two DNS servers:
1. **dns01** (10.206.213.250) - Primary DNS server configured with BIND9
2. **dns02** (10.206.213.251) - Secondary DNS server for DNS services

The current setup includes:
- DNS installation playbook (`ansible/playbooks/dns_install.yml`)
- Stork agent deployment playbook (`ansible/playbooks/stork_agent.yml`)  
- Terraform configuration for both servers in `terraform/env/dns/`
- DNS-specific tfvars files (`dns01.tfvars`, `dns02.tfvars`)
- Cloud-init configuration that provisions ansible user with SSH key and base packages