resource "kubernetes_namespace_v1" "monitoring" {
  metadata {
    name = "monitoring"
  }
}

resource "helm_release" "mimir" {
  name       = "mimir"
  repository = "https://grafana.github.io/helm-charts"
  chart      = "mimir-distributed"
  version    = "6.0.2"
  namespace  = kubernetes_namespace_v1.monitoring.metadata[0].name
  timeout    = 600

  values = [
    yamlencode({
      mimir = {
        structuredConfig = {
          multitenancy_enabled = false

          common = {
            storage = {
              backend = "s3"
              s3 = {
                bucket_name       = aws_s3_bucket.mimir.id
                endpoint          = "s3.${var.s3_region}.amazonaws.com"
                region            = var.s3_region
                access_key_id     = aws_iam_access_key.mimir.id
                secret_access_key = aws_iam_access_key.mimir.secret
              }
            }
          }

          # Mimir 3.0 新架構：透過 Kafka 解耦讀寫路徑
          ingest_storage = {
            enabled = true
            kafka = {
              address                              = "kafka.monitoring.svc.cluster.local:9092"
              topic                                = "mimir-ingest"
              auto_create_topic_default_partitions = 1
            }
          }

          ingester = {
            ring = {
              replication_factor = 1
            }
          }

          store_gateway = {
            sharding_ring = {
              replication_factor = 1
            }
          }

          distributor = {
            # Kafka 寫入較慢，延長 remote timeout
            remote_timeout = "5s"
          }
        }
      }

      # 小型叢集：關閉 zone-aware replication，各元件只部署 1 個 replica
      ingester = {
        replicas = 1
        zoneAwareReplication = {
          enabled = false
        }
      }

      distributor = {
        replicas = 1
      }

      querier = {
        replicas = 1
      }

      query_frontend = {
        replicas = 1
      }

      query_scheduler = {
        replicas = 1
      }

      store_gateway = {
        replicas = 1
        zoneAwareReplication = {
          enabled = false
        }
      }

      compactor = {
        replicas = 1
        persistentVolume = {
          enabled = false
        }
      }

      # 不需要的元件
      ruler = {
        enabled = false
      }

      alertmanager = {
        enabled = false
      }

      # 關閉內建 MinIO，改用外部 AWS S3
      minio = {
        enabled = false
      }

      # 關閉內建 demo Kafka（使用獨立部署的 Kafka）
      kafka = {
        enabled = false
      }

      # 小型叢集不需要 rollout operator
      rollout_operator = {
        enabled = false
      }
    })
  ]

  depends_on = [kubernetes_namespace_v1.monitoring, kubernetes_stateful_set_v1.kafka]
}
