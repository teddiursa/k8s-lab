resource "proxmox_virtual_environment_vm" "node" {
  for_each = var.nodes

  name          = each.key
  vm_id         = each.value.vm_id
  node_name     = var.proxmox_node
  pool_id       = var.pool_id
  description   = "Managed by Terraform (k8s-lab)"
  tags          = ["k8s-lab", "terraform"]
  machine       = "q35"
  scsi_hardware = "virtio-scsi-single"
  on_boot       = false # started on demand with cluster.sh

  # Terraform would reboot every node at once, which would break etcd quorum.
  reboot_after_update = false

  # The empty disk falls through to the ISO once; after install the disk wins.
  boot_order = ["scsi0", "ide2"]

  agent {
    enabled = true
  }

  cpu {
    cores = var.node_size.cores
    type  = "host"
  }

  # No ballooning: kubelet assumes its memory is really there.
  memory {
    dedicated = var.node_size.memory_mb
  }

  disk {
    datastore_id = var.datastore_id
    interface    = "scsi0"
    size         = var.node_size.disk_gb
    file_format  = "raw"
    discard      = "on"
    ssd          = true
    iothread     = true
  }

  # Longhorn's disk, kept apart so application data can't fill the system disk.
  disk {
    datastore_id = var.datastore_id
    interface    = "scsi1"
    size         = var.node_size.data_disk_gb
    file_format  = "raw"
    discard      = "on"
    ssd          = true
    iothread     = true
  }

  cdrom {
    file_id   = proxmox_download_file.talos_iso.id
    interface = "ide2"
  }

  network_device {
    bridge  = var.network.bridge
    vlan_id = var.network.vlan_id
  }

  operating_system {
    type = "l26"
  }

  # Gives Talos its static address before it has a machine config.
  initialization {
    datastore_id = var.datastore_id
    interface    = "ide0"

    dns {
      servers = var.network.nameservers
    }

    ip_config {
      ipv4 {
        address = "${each.value.ip}/${var.network.prefix}"
        gateway = var.network.gateway
      }
    }
  }
}
