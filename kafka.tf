resource "kubernetes_service_v1" "kafka" {
  metadata {
    name      = "kafka"
    namespace = kubernetes_namespace_v1.monitoring.metadata[0].name
  }

  spec {
    selector = {
      app = "kafka"
    }

    port {
      name        = "client"
      port        = 9092
      target_port = 9092
    }

    port {
      name        = "controller"
      port        = 9093
      target_port = 9093
    }

    type = "ClusterIP"
  }
}

resource "kubernetes_stateful_set_v1" "kafka" {
  metadata {
    name      = "kafka"
    namespace = kubernetes_namespace_v1.monitoring.metadata[0].name
  }

  spec {
    service_name = kubernetes_service_v1.kafka.metadata[0].name
    replicas     = 1

    selector {
      match_labels = {
        app = "kafka"
      }
    }

    template {
      metadata {
        labels = {
          app = "kafka"
        }
      }

      spec {
        security_context {
          fs_group = 1000
        }

        container {
          name  = "kafka"
          image = "apache/kafka:3.9.0"

          port {
            name           = "client"
            container_port = 9092
          }

          port {
            name           = "controller"
            container_port = 9093
          }

          # KRaft 模式（combined controller + broker），單節點
          env {
            name  = "KAFKA_NODE_ID"
            value = "1"
          }
          env {
            name  = "KAFKA_PROCESS_ROLES"
            value = "broker,controller"
          }
          env {
            name  = "KAFKA_LISTENERS"
            value = "PLAINTEXT://:9092,CONTROLLER://:9093"
          }
          env {
            name  = "KAFKA_ADVERTISED_LISTENERS"
            value = "PLAINTEXT://kafka.monitoring.svc.cluster.local:9092"
          }
          env {
            name  = "KAFKA_CONTROLLER_LISTENER_NAMES"
            value = "CONTROLLER"
          }
          env {
            name  = "KAFKA_LISTENER_SECURITY_PROTOCOL_MAP"
            value = "CONTROLLER:PLAINTEXT,PLAINTEXT:PLAINTEXT"
          }
          env {
            name  = "KAFKA_CONTROLLER_QUORUM_VOTERS"
            value = "1@localhost:9093"
          }
          env {
            name  = "KAFKA_OFFSETS_TOPIC_REPLICATION_FACTOR"
            value = "1"
          }
          env {
            name  = "KAFKA_TRANSACTION_STATE_LOG_REPLICATION_FACTOR"
            value = "1"
          }
          env {
            name  = "KAFKA_TRANSACTION_STATE_LOG_MIN_ISR"
            value = "1"
          }
          # Mimir 每筆 record 最大 ~16MB，預設 1MB 不足
          env {
            name  = "KAFKA_MESSAGE_MAX_BYTES"
            value = "16777216"
          }
          env {
            name  = "KAFKA_AUTO_CREATE_TOPICS_ENABLE"
            value = "true"
          }
          # KRaft cluster ID（固定值，格式為 base64url UUID）
          env {
            name  = "CLUSTER_ID"
            value = "q1Sh08coT1GwerVjXsPC1g"
          }

          resources {
            requests = {
              cpu    = "250m"
              memory = "512Mi"
            }
            limits = {
              cpu    = "500m"
              memory = "1Gi"
            }
          }

          env {
            name  = "KAFKA_LOG_DIRS"
            value = "/data/kafka-logs"
          }

          volume_mount {
            name       = "kafka-data"
            mount_path = "/data"
          }
        }
      }
    }

    volume_claim_template {
      metadata {
        name = "kafka-data"
      }

      spec {
        access_modes       = ["ReadWriteOnce"]
        storage_class_name = "linode-block-storage"

        resources {
          requests = {
            storage = "10Gi"
          }
        }
      }
    }
  }

  depends_on = [kubernetes_namespace_v1.monitoring]
}
