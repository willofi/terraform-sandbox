variable "db_password" {
  description = "Password for the PostgreSQL admin user."
  type        = string
  sensitive   = true

  validation {
    condition     = length(var.db_password) >= 8
    error_message = "The database password must be at least 8 characters long."
  }
}

variable "ssh_allowed_cidr_blocks" {
  description = "CIDR blocks allowed to SSH into the API server."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for cidr in var.ssh_allowed_cidr_blocks : can(cidrhost(cidr, 0))])
    error_message = "Each SSH allowed entry must be a valid CIDR block, for example 203.0.113.10/32."
  }
}

variable "ec2_key_pair_name" {
  description = "Name of the existing AWS EC2 key pair used for SSH access to the API server."
  type        = string
}

variable "route53_api_zone_id" {
  description = "Route 53 hosted zone ID for the delegated API domain."
  type        = string
}

variable "api_domain_name" {
  description = "Fully qualified API domain name."
  type        = string
}

variable "api_upstream_port" {
  description = "Local port where the API server listens on the EC2 instance."
  type        = number
  default     = 3000
}

variable "ecr_repository_name" {
  description = "Name of the ECR repository for the API Docker image."
  type        = string
  default     = "tf-test-api"
}

variable "ecr_image_retention_count" {
  description = "Number of recent tagged ECR images to keep."
  type        = number
  default     = 10
}

variable "api_image_tag" {
  description = "Default API image tag deployed by the EC2 deploy script."
  type        = string
  default     = "api-dev"
}

variable "codecommit_repository_name" {
  description = "Name of the CodeCommit repository that stores the monorepo."
  type        = string
  default     = "tf-test-monorepo"
}

variable "codecommit_branch_name" {
  description = "CodeCommit branch that triggers the dev API pipeline."
  type        = string
  default     = "main"
}

variable "codebuild_project_name" {
  description = "Name of the CodeBuild project that builds and deploys the API."
  type        = string
  default     = "dev-api-build-deploy"
}

variable "codepipeline_name" {
  description = "Name of the CodePipeline pipeline for the dev API."
  type        = string
  default     = "dev-api-pipeline"
}
