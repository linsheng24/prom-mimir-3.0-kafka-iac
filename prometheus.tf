resource "helm_release" "prometheus" {
  name       = "prometheus"
  repository = "oci://ghcr.io/prometheus-community/charts"
  chart      = "prometheus"
  version    = "27.5.1"
  namespace  = "monitoring"

  depends_on = [helm_release.mimir]

  values = [
    yamlencode({
      server = {
        global = {
          external_labels = {
            cluster = "linode-k8s"
            replica = "0"
          }
        }

        remoteWrite = [
          {
            url = "http://mimir-distributor.monitoring.svc.cluster.local:8080/api/v1/push"
          }
        ]

        persistentVolume = {
          enabled = false
        }
      }

      alertmanager = {
        persistentVolume = {
          enabled = false
        }
      }
    })
  ]
}
