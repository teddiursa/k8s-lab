# Talos has no package manager, so extensions are baked in by the Image Factory.
# iscsi-tools and util-linux-tools are there for Longhorn later.
resource "talos_image_factory_schematic" "this" {
  schematic = yamlencode({
    customization = {
      systemExtensions = {
        officialExtensions = [
          "siderolabs/iscsi-tools",
          "siderolabs/qemu-guest-agent",
          "siderolabs/util-linux-tools",
        ]
      }
    }
  })
}

data "talos_image_factory_urls" "this" {
  talos_version = var.talos_version
  schematic_id  = talos_image_factory_schematic.this.id
  platform      = "nocloud"
}

resource "proxmox_download_file" "talos_iso" {
  node_name    = var.proxmox_node
  datastore_id = var.datastore_id
  content_type = "iso"
  file_name    = "talos-${var.talos_version}-${var.cluster_name}.iso"
  url          = data.talos_image_factory_urls.this.urls.iso
  overwrite    = false
}
