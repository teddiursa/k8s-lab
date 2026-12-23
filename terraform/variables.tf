variable "proxmox_insecure" {
  description = "Skip TLS verification, for a Proxmox host with a self-signed certificate."
  type        = bool
  default     = false
}

variable "proxmox_node" {
  type    = string
  default = "pve"
}

variable "pool_id" {
  description = "Existing Proxmox pool. The API token only has VM rights inside it."
  type        = string
  default     = "k8s-lab"
}

variable "datastore_id" {
  description = "Holds the VM disks and the Talos ISO."
  type        = string
}

variable "cluster_name" {
  type    = string
  default = "k8s-lab"
}

variable "talos_version" {
  type    = string
  default = "v1.14.8"
}

variable "kubernetes_version" {
  description = "Held at the minor version the current Cilium release is built against."
  type        = string
  default     = "1.36.8"
}

variable "network" {
  type = object({
    bridge      = string
    vlan_id     = number
    prefix      = number
    gateway     = string
    nameservers = list(string)
    api_vip     = string
  })
}

variable "nodes" {
  description = "Control plane nodes, which also run workloads. Keyed by hostname."
  type = map(object({
    vm_id = number
    ip    = string
  }))

  validation {
    condition     = length(var.nodes) % 2 == 1
    error_message = "Use an odd number of control plane nodes so etcd can keep quorum."
  }
}

variable "node_size" {
  type = object({
    cores        = number
    memory_mb    = number
    disk_gb      = number
    data_disk_gb = number
  })
  default = {
    cores        = 4
    memory_mb    = 6144
    disk_gb      = 50
    data_disk_gb = 60
  }
}
