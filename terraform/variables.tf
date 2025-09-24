# General Variables
variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "eu-central-1"
}

variable "aws_account_id" {
  description = "AWS Account ID"
  type        = string
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "production"
}

variable "project_name" {
  description = "Name of the project"
  type        = string
  default     = "flask-app-xray"
}

# Network Variables
variable "vpc_cidr" {
  description = "CIDR block for VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "az_count" {
  description = "Number of AZs to cover in a given region"
  type        = number
  default     = 2
}

# Application Variables
variable "flask_app_port" {
  description = "Port exposed by the Flask application"
  type        = number
  default     = 5000
}

# EC2 Variables
variable "ec2_instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.micro"
}

variable "ec2_min_size" {
  description = "Minimum number of EC2 instances"
  type        = number
  default     = 2
}

variable "ec2_max_size" {
  description = "Maximum number of EC2 instances"
  type        = number
  default     = 10
}

variable "ec2_desired_capacity" {
  description = "Desired number of EC2 instances"
  type        = number
  default     = 2
}

variable "create_key_pair" {
  description = "Create a new key pair for EC2 instances"
  type        = bool
  default     = false
}

variable "public_key" {
  description = "Public key for EC2 instances (required if create_key_pair is true)"
  type        = string
  default     = ""
}

variable "key_name" {
  description = "Name of existing EC2 key pair (required if create_key_pair is false)"
  type        = string
  default     = ""
}

variable "create_bastion" {
  description = "Create bastion host for SSH access"
  type        = bool
  default     = false
}

variable "bastion_allowed_cidrs" {
  description = "CIDR blocks allowed to access bastion host"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "service_version" {
  description = "Version of the Flask application"
  type        = string
  default     = "1.0.5"
}

# Redis Variables
variable "redis_node_type" {
  description = "ElastiCache node type"
  type        = string
  default     = "cache.t3.micro"
}

variable "redis_num_cache_nodes" {
  description = "Number of cache nodes"
  type        = number
  default     = 1
}

variable "redis_auth_token" {
  description = "Auth token for Redis cluster"
  type        = string
  sensitive   = true
}

# Load Balancer Variables
variable "enable_deletion_protection" {
  description = "Enable deletion protection for ALB"
  type        = bool
  default     = false
}

# Logging Variables
variable "log_retention_days" {
  description = "CloudWatch log retention in days"
  type        = number
  default     = 7
}

# Optional Variables
variable "ssl_certificate_arn" {
  description = "ARN of SSL certificate for HTTPS listener"
  type        = string
  default     = ""
}

# CodePipeline Variables
variable "source_bucket_name" {
  description = "S3 bucket name for source code"
  type        = string
}

variable "source_object_key" {
  description = "S3 object key for source code zip file"
  type        = string
  default     = "source.zip"
}

variable "codebuild_compute_type" {
  description = "CodeBuild compute type"
  type        = string
  default     = "BUILD_GENERAL1_SMALL"
}

variable "codebuild_image" {
  description = "CodeBuild image"
  type        = string
  default     = "aws/codebuild/amazonlinux2-x86_64-standard:5.0"
}

# Webhook Variables
variable "enable_github_webhook" {
  description = "Enable GitHub webhook for CodePipeline"
  type        = bool
  default     = false
}

variable "github_webhook_secret" {
  description = "GitHub webhook secret token"
  type        = string
  sensitive   = true
  default     = ""
}

variable "enable_s3_trigger" {
  description = "Enable S3 trigger for CodePipeline"
  type        = bool
  default     = true
}

variable "enable_ec2_deploy_lambda" {
  description = "Enable Lambda function for EC2 deployment updates"
  type        = bool
  default     = true
}

# Tags
variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default = {
    Project     = "FlaskAppXRay"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}
