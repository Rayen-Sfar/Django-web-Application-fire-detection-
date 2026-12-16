variable "aws_region" {
  description = "AWS region for the Smart For Green infrastructure."
  type        = string
  default     = "eu-west-1"
}

variable "project_name" {
  description = "Short project identifier used in resource names."
  type        = string
  default     = "smartforgreen"
}

variable "vpc_cidr" {
  description = "IPv4 CIDR for the project VPC."
  type        = string
  default     = "10.20.0.0/16"
}

variable "cluster_version" {
  description = "Supported Kubernetes version for EKS."
  type        = string
  default     = "1.37"
}

variable "db_engine_version" {
  description = "RDS PostgreSQL minor version with supported PostGIS extension."
  type        = string
  default     = "17.12"
}

variable "cluster_endpoint_public_access_cidrs" {
  description = "Required trusted IPv4 CIDRs allowed to reach the EKS public API endpoint. Use your current public IP /32."
  type        = list(string)
  nullable    = false
}

variable "node_instance_types" {
  description = "EC2 types used by the EKS managed node group."
  type        = list(string)
  default     = ["t3.medium"]
}

variable "node_min_size" {
  type    = number
  default = 1
}

variable "node_desired_size" {
  type    = number
  default = 1
}

variable "node_max_size" {
  type    = number
  default = 2
}

variable "db_instance_class" {
  description = "RDS instance class; confirm regional availability and current pricing before apply."
  type        = string
  default     = "db.t4g.micro"
}

variable "db_name" {
  type    = string
  default = "smartforgreen"
}

variable "db_username" {
  type    = string
  default = "smartforgreen_admin"
}

variable "db_backup_retention_days" {
  type    = number
  default = 7
}

variable "tags" {
  type = map(string)
  default = {
    Project   = "SmartForGreen"
    ManagedBy = "Terraform"
  }
}
