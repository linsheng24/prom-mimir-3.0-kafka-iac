variable "linode_token" {
  description = "Token for the linode provider"
  type        = string
  default     = ""
}

variable "aws_access_key" {
  description = "AWS access key for S3"
  type        = string
  sensitive   = true
}

variable "aws_secret_key" {
  description = "AWS secret key for S3"
  type        = string
  sensitive   = true
}

variable "grafana_admin_password" {
  description = "Grafana admin password"
  type        = string
  sensitive   = true
}

variable "s3_region" {
  description = "AWS region for S3 bucket"
  type        = string
  default     = "ap-northeast-1"
}
