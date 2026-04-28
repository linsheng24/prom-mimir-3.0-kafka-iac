terraform {
  required_providers {
    linode = {
      source = "linode/linode"
    }
    helm = {
      source  = "hashicorp/helm"
      version = ">= 2.9"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 2.20"
    }
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "linode" {
  token = var.linode_token
}

provider "aws" {
  region     = var.s3_region
  access_key = var.aws_access_key
  secret_key = var.aws_secret_key
}

provider "helm" {
  kubernetes = {
    host                   = yamldecode(base64decode(linode_lke_cluster.cluster.kubeconfig)).clusters.0.cluster.server
    cluster_ca_certificate = base64decode(yamldecode(base64decode(linode_lke_cluster.cluster.kubeconfig)).clusters.0.cluster.certificate-authority-data)
    token                  = yamldecode(base64decode(linode_lke_cluster.cluster.kubeconfig)).users.0.user.token
  }
}

provider "kubernetes" {
  host                   = yamldecode(base64decode(linode_lke_cluster.cluster.kubeconfig)).clusters.0.cluster.server
  cluster_ca_certificate = base64decode(yamldecode(base64decode(linode_lke_cluster.cluster.kubeconfig)).clusters.0.cluster.certificate-authority-data)
  token                  = yamldecode(base64decode(linode_lke_cluster.cluster.kubeconfig)).users.0.user.token
}
