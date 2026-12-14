# DNS repo: inventory restructure

Copy the `ansible/` folder over your repo's `ansible/`, then delete:

- `ansible/inventory.yml` (replaced by `ansible/inventory/inventory.yml`)
- `ansible/roles/bind9_config/defaults/` (the whole folder)

## Resulting layout

```
ansible/
  ansible.cfg                          # inventory = inventory/inventory.yml
  inventory/
    inventory.yml                      # all -> dns_servers -> dns01
    group_vars/dns_servers.yml         # common to every DNS server
    host_vars/dns01/                   # note: the folder is host_vars, not host_vars.yml
      main.yml                         # dns01 identity
      network.yml                      # IP, SSH user, listen addresses
  playbooks/  add_hosts.yml  dns_install.yml  stork_agent.yml   (unchanged)
  roles/      bind9_config (no defaults/)  bind9_install  stork_agent
  vars/       add_dhcp_server.yml  add_hosts.yml  stork_agent.yml        (unchanged, vars_files)
```

## Where each variable went

| Variable | Now in |
|---|---|
| `bind_domain`, `bind_reverse_zone`, `bind_ptr_prefix`, `bind_zone_dir`, `bind_default_ttl` | `group_vars/dns_servers.yml` |
| `bind_lan`, `bind_forwarders` | `group_vars/dns_servers.yml` |
| `bind_ansible_key_name`, `bind_ansible_key_secret` | `group_vars/dns_servers.yml` |
| `bind_server_name` | `host_vars/dns01/main.yml` |
| `bind_server_ip`, `bind_listen_on` (and `ansible_host`, `ansible_user`) | `host_vars/dns01/network.yml` |
| `dns_static_hosts`, `dhcp_servers`, `stork_*` | unchanged: `vars/*.yml` |

The IP is now set once (`ansible_host` in `network.yml`); `bind_server_ip` and
`bind_listen_on` follow it.

## Things to know

- **Precedence** (highest first): `vars_files` in the playbook, `host_vars`,
  `group_vars`, role defaults. Define each variable in one place only; a copy
  in a lower level is silently ignored.
- With `defaults/` gone, the first task of `bind9_config` now checks that every
  required variable is defined and names the missing one, instead of failing
  with an "undefined variable" error later.
- A new DNS server (e.g. dns02): add it under `dns_servers` in
  `inventory.yml`, create `host_vars/dns02/`, and point a playbook at it. Common
  settings are inherited.
- Optional tidy: `stork_agent_host` in `vars/stork_agent.yml` repeats the IP.
  Delete that line and the role uses `ansible_host` automatically.

## Checked

Against a real BIND 9.18 the playbook ran with `changed=0` and produced
byte-identical `named.conf.options` and `named.conf.local`, so the move changes
nothing on dns01. ansible-lint (production profile) and `yamllint -s` pass.
