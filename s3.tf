resource "aws_s3_bucket" "mimir" {
  bucket = "mimir-metrics-${linode_lke_cluster.cluster.id}"

  tags = {
    Name = "mimir-metrics"
  }
}

resource "aws_s3_bucket_versioning" "mimir" {
  bucket = aws_s3_bucket.mimir.id

  versioning_configuration {
    status = "Suspended"
  }
}

resource "aws_iam_user" "mimir" {
  name = "mimir-s3-user"
}

resource "aws_iam_user_policy" "mimir" {
  name = "mimir-s3-policy"
  user = aws_iam_user.mimir.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject",
          "s3:ListBucket",
        ]
        Resource = [
          aws_s3_bucket.mimir.arn,
          "${aws_s3_bucket.mimir.arn}/*",
        ]
      }
    ]
  })
}

resource "aws_iam_access_key" "mimir" {
  user = aws_iam_user.mimir.name
}
