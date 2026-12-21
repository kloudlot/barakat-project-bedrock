terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project = var.project
    }
  }

  skip_credentials_validation = var.use_emulator
  skip_metadata_api_check     = var.use_emulator
  skip_region_validation      = var.use_emulator

  endpoints {
    ec2            = var.use_emulator ? "https://127.0.0.1:9297" : null
    eks            = var.use_emulator ? "https://127.0.0.1:9297" : null
    ecr            = var.use_emulator ? "https://127.0.0.1:9297" : null
    elasticache    = var.use_emulator ? "https://127.0.0.1:9297" : null
    iam            = var.use_emulator ? "https://127.0.0.1:9297" : null
    secretsmanager = var.use_emulator ? "https://127.0.0.1:9297" : null
    sts            = var.use_emulator ? "https://127.0.0.1:9297" : null
  }

  custom_ca_bundle = var.use_emulator ? pathexpand("~/.aws/emulator/9297/ca.pem") : null
}
