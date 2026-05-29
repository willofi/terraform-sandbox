terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "ap-northeast-2" # 서울 리전

  default_tags {
    tags = {
      Project     = "node-project"
      Environment = "dev"
      ManagedBy   = "Terraform"
    }
  }
}
