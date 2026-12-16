output "aws_region" {
  value       = var.aws_region
  description = "Deployment region."
}

output "eks_cluster_name" {
  value       = aws_eks_cluster.this.name
  description = "EKS cluster name."
}

output "ecr_repository_url" {
  value       = aws_ecr_repository.app.repository_url
  description = "Private ECR URL for the application image."
}

output "rds_endpoint" {
  value       = aws_db_instance.this.address
  description = "Private PostgreSQL endpoint; reachable only from EKS."
}

output "rds_master_secret_arn" {
  value       = aws_db_instance.this.master_user_secret[0].secret_arn
  description = "Secrets Manager ARN containing the generated RDS master credentials."
}

output "media_bucket_name" {
  value       = aws_s3_bucket.media.bucket
  description = "Private S3 bucket for Django uploaded media."
}

output "media_irsa_role_arn" {
  value       = aws_iam_role.media.arn
  description = "IAM role ARN to annotate the Kubernetes application service account."
}
