locals {
  first_node_ip = var.nodes[sort(keys(var.nodes))[0]].ip
}

resource "talos_machine_secrets" "this" {
  talos_version = var.talos_version
}

data "talos_machine_configuration" "node" {
  for_each = var.nodes

  cluster_name       = var.cluster_name
  cluster_endpoint   = "https://${var.network.api_vip}:6443"
  machine_type       = "controlplane"
  machine_secrets    = talos_machine_secrets.this.machine_secrets
  talos_version      = var.talos_version
  kubernetes_version = var.kubernetes_version

  config_patches = concat([for doc in [
    {
      kind         = "UnattendedInstallConfig"
      installer    = { image = data.talos_image_factory_urls.this.urls.installer }
      provisioning = { diskSelector = { match = "disk.dev_path == \"/dev/sda\"" } }
    },
    {
      kind     = "HostnameConfig"
      auto     = "off"
      hostname = each.key
    },
    {
      kind        = "ResolverConfig"
      nameservers = [for ip in var.network.nameservers : { address = ip }]
    },
    # "net0" is the VM's one virtio NIC, whatever name the kernel gives it.
    {
      kind     = "LinkAliasConfig"
      name     = "net0"
      selector = { match = "link.driver == \"virtio_net\"" }
    },
    {
      kind      = "LinkConfig"
      name      = "net0"
      up        = true
      addresses = [{ address = "${each.value.ip}/${var.network.prefix}" }]
      routes    = [{ gateway = var.network.gateway }]
    },
    # The nodes elect one holder for this address, so the API survives losing a node.
    {
      kind = "Layer2VIPConfig"
      name = var.network.api_vip
      link = "net0"
    },
    # Mounted at /var/mnt/longhorn, which Talos also shares with the kubelet.
    {
      kind = "UserVolumeConfig"
      name = "longhorn"
      provisioning = {
        diskSelector = { match = "!system_disk && !disk.cdrom && !disk.readonly" }
        minSize      = "10GB"
        grow         = true
      }
      filesystem = { type = "xfs" }
    },
    ] : yamlencode(merge({ apiVersion = "v1alpha1" }, doc))],
    [
      # Every node is a control plane, so let them run workloads and serve
      # load balancer addresses.
      <<-EOT
      apiVersion: v1alpha1
      kind: KubeNodeConfig
      labels:
        node.kubernetes.io/exclude-from-external-load-balancers:
          $patch: delete
      taints:
        node-role.kubernetes.io/control-plane:
          $patch: delete
      EOT
      ,
      # Cilium replaces both of these. Leaving out KubeProxyConfig would mean "on".
      <<-EOT
      apiVersion: v1alpha1
      kind: KubeFlannelCNIConfig
      $patch: delete
      EOT
      ,
      <<-EOT
      apiVersion: v1alpha1
      kind: KubeProxyConfig
      enabled: false
      EOT
      ,
  ])
}

data "talos_client_configuration" "this" {
  cluster_name         = var.cluster_name
  client_configuration = talos_machine_secrets.this.client_configuration
  endpoints            = [for n in var.nodes : n.ip]
  nodes                = [for n in var.nodes : n.ip]
}

resource "talos_machine_configuration_apply" "node" {
  for_each = var.nodes

  client_configuration        = talos_machine_secrets.this.client_configuration
  machine_configuration_input = data.talos_machine_configuration.node[each.key].machine_configuration
  node                        = each.value.ip

  depends_on = [proxmox_virtual_environment_vm.node]
}

# Runs once, on one node; the others join its etcd.
resource "talos_machine_bootstrap" "this" {
  client_configuration = talos_machine_secrets.this.client_configuration
  node                 = local.first_node_ip

  depends_on = [talos_machine_configuration_apply.node]
}

resource "talos_cluster_kubeconfig" "this" {
  client_configuration = talos_machine_secrets.this.client_configuration
  node                 = local.first_node_ip

  depends_on = [talos_machine_bootstrap.this]
}
