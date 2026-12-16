# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

This repository implements a complete infrastructure-as-code solution that:
- Provisions Ubuntu 24.04 VMs on LXD using Terraform with a reusable lxd-vm module
- Configures VMs with cloud-init for automated setup  
- Deploys applications via Ansible playbooks and local roles
- Manages environments (dev/prod) with separate state management per VM in MinIO
- Provides CI/CD automation through local Gitea Actions workflows

## Architecture

### Terraform Components
- Uses a reusable `lxd-vm` module for provisioning Ubuntu 24.04 VMs on LXD
- Supports two module strategies: reusable modules from `admin/reusable-modules` or local copy in `terraform/modules/lxd-vm/`
- Each environment (dev/prod) has its own directory with Terraform configuration
- State is managed in MinIO/S3 at `s3://terraform-state/state/<environment>/<vm_name>/terraform.tfstate`
- VM naming convention: `<environment>-<os_type>-<vm_name>` (e.g. `dev-ubuntu-vm-dev01`)

### Ansible Components  
- Uses a hybrid approach with both local roles and self-hosted Ansible Galaxy roles
- Local roles are in `ansible/roles/` directory
- Galaxy roles are sourced from self-hosted Gitea repos via `ansible/requirements.yml`
- Dynamic inventory system using `VM_IP` environment variable
- Playbooks are in `ansible/playbooks/` directory

## Key Commands

### Terraform
```bash
# Validate configuration
terraform validate

# Format all .tf files
terraform fmt -check -diff

# Initialize environment (example for dev)
cd terraform/env/dev
terraform init -backend-config="endpoint=http://minio-host:9000" \
  -backend-config="bucket=terraform-state" \
  -backend-config="key=state/dev/dev01/terraform.tfstate" \
  -backend-config="region=us-east-1" \
  -backend-config="access_key=<key>" \
  -backend-config="secret_key=<secret>" \
  -backend-config="skip_credentials_validation=true" \
  -backend-config="skip_metadata_api_check=true" \
  -backend-config="skip_requesting_account_id=true" \
  -backend-config="force_path_style=true"

# Plan changes
terraform plan -var-file="dev01.tfvars"

# Apply changes
terraform apply -auto-approve -var-file="dev01.tfvars"

# Show outputs
terraform output vm_ip

# Destroy VM
terraform destroy -var-file="dev01.tfvars"
```

### Ansible
```bash
# Run ansible-lint on playbook
ansible-lint ansible/playbook.yml

# Validate playbook syntax
ansible-playbook ansible/playbook.yml --syntax-check

# Run playbook manually (example)
VM_IP=192.168.1.100
ansible-playbook -i "$VM_IP," \
  -u ansible \
  --private-key ~/.ssh/id_rsa \
  ansible/playbook.yml
```

## Secrets Management

The repository supports two secret management strategies:
1. **OpenBao Vault** (default): Uses short-lived tokens and secrets stored in OpenBao KV v2 paths
2. **Gitea org secrets**: Direct secrets configured at the Gitea organization level

Secrets required for operations include:
- LXD connection details (address, certificates)
- MinIO/S3 credentials
- Ansible SSH keys
- Environment-specific variables

## Development Workflow

1. Create a feature branch from main
2. Add/edit `.tfvars` files under `terraform/env/<env>/`
3. Open PR - automated Terraform and Ansible checks run
4. Merge to main
5. Manually trigger Terraform Apply workflow via Gitea Actions 
6. Manually trigger Ansible Deploy workflow via Gitea Actions

## Important Files and Directories

- `terraform/modules/lxd-vm/cloud-init/user-data.yaml` - Cloud-init template that sets up the VM with ansible user, SSH hardening, and base packages
- `ansible/roles/` - Local Ansible roles for common OS setup and Docker installation
- `.gitea/workflows/` - Gitea Actions workflows for CI/CD automation
- `ansible/inventory/inventory.yml` - Dynamic inventory using VM_IP environment variable