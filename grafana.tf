resource "kubernetes_secret_v1" "grafana_admin" {
  metadata {
    name      = "grafana-admin-credentials"
    namespace = "monitoring"
  }

  data = {
    admin-user     = "admin"
    admin-password = var.grafana_admin_password
  }
}

resource "helm_release" "grafana" {
  name       = "grafana"
  repository = "https://grafana.github.io/helm-charts"
  chart      = "grafana"
  namespace  = "monitoring"

  depends_on = [helm_release.mimir, kubernetes_secret_v1.grafana_admin]

  values = [
    yamlencode({
      admin = {
        existingSecret = kubernetes_secret_v1.grafana_admin.metadata[0].name
        userKey        = "admin-user"
        passwordKey    = "admin-password"
      }

      datasources = {
        "datasources.yaml" = {
          apiVersion = 1
          datasources = [
            {
              name      = "Mimir"
              type      = "prometheus"
              url       = "http://mimir-query-frontend.monitoring.svc.cluster.local:8080/prometheus"
              access    = "proxy"
              isDefault = true
            }
          ]
        }
      }

      service = {
        type = "LoadBalancer"
      }
    })
  ]
}
