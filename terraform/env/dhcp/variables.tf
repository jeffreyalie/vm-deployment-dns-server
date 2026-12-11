# ---------------------------------------------------------------------------
# LXD Provider Configuration
# ---------------------------------------------------------------------------

variable "lxd_address" {
  type = string
}

# variable "lxd_trust_password" {
#   type        = string
#   description = "The trust password for the LXD host"
#   sensitive   = true
# }

# ---------------------------------------------------------------------------
# VM Configuration (defined in tfvars)
# ---------------------------------------------------------------------------

variable "vm_name" {
  type = string
}

variable "os_type" {
  type    = string
  description = "Combined in locals to form vm name"
}

variable "environment" {
  type        = string
  description = "Passed from GHA input TFVAR_environment (e.g. dev, staging, prod) amd Combined in locals to form vm name"
}

variable "static_ip" {
  description = "Optional static IPv4 address with CIDR prefix"
  type        = string
  default     = null

  validation {
    condition = var.static_ip == null || (
      var.gateway != null &&
      length(var.dns_servers) > 0
    )
    error_message = "When static_ip is configured, gateway and at least one DNS server must also be provided."
  }
}

variable "gateway" {
  description = "Gateway for static IPv4 configuration"
  type        = string
  default     = null
}

variable "dns_servers" {
  description = "DNS servers for static IPv4 configuration"
  type        = list(string)
  default     = []
}

variable "image" {
  type    = string
  default = "ubuntu-26.04-vm"
}

variable "network" {
  type    = string
  default = "lxdbr0"
}

variable "storage_pool" {
  type = string
}

variable "disk_size" {
  type = string
}

variable "cpu_count" {
  type = number
}

variable "memory_size" {
  type = string
}

# ---------------------------------------------------------------------------
# SSH Configuration (Ansible) - cloud init will use this to setup the VM for Ansible access
# ---------------------------------------------------------------------------

variable "ansible_ssh_public_key" {
  type = string
}
