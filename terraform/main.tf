# Spring PetClinic - AWS Infrastructure
# Migrated from Azure StackGen appStack

terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.20"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.10"
    }
  }
}

provider "aws" {
  region = var.aws_region
  
  default_tags {
    tags = {
      Project     = "spring-petclinic"
      Environment = var.environment
      ManagedBy   = "terraform"
      Owner       = "devops-team"
      CostCenter  = "IT-001"
    }
  }
}

# Data sources
data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_caller_identity" "current" {}

# VPC Module
module "vpc" {
  source = "./modules/vpc"
  
  vpc_name             = "petclinic-${var.environment}"
  vpc_cidr             = var.vpc_cidr
  availability_zones   = data.aws_availability_zones.available.names
  environment          = var.environment
  
  tags = {
    Name = "petclinic-${var.environment}-vpc"
  }
}

# Security Groups Module
module "security" {
  source = "./modules/security"
  
  vpc_id     = module.vpc.vpc_id
  vpc_cidr   = var.vpc_cidr
  environment = var.environment
  
  depends_on = [module.vpc]
}

# RDS MySQL Module
module "rds" {
  source = "./modules/rds"
  
  vpc_id              = module.vpc.vpc_id
  private_subnet_ids  = module.vpc.private_subnet_ids
  security_group_ids  = [module.security.rds_security_group_id]
  environment         = var.environment
  
  db_instance_class   = var.db_instance_class
  db_allocated_storage = var.db_allocated_storage
  db_username         = var.db_username
  db_password         = var.db_password
  db_name             = var.db_name
  
  depends_on = [module.vpc, module.security]
}

# EKS Cluster Module
module "eks" {
  source = "./modules/eks"
  
  cluster_name    = "petclinic-${var.environment}"
  cluster_version = var.kubernetes_version
  
  vpc_id          = module.vpc.vpc_id
  subnet_ids      = module.vpc.private_subnet_ids
  
  node_groups = {
    main = {
      instance_types = var.node_instance_types
      capacity_type  = "ON_DEMAND"
      min_size      = var.node_min_size
      max_size      = var.node_max_size
      desired_size  = var.node_desired_size
    }
  }
  
  depends_on = [module.vpc, module.security]
}

# Application Load Balancer
module "alb" {
  source = "./modules/alb"
  
  vpc_id             = module.vpc.vpc_id
  public_subnet_ids  = module.vpc.public_subnet_ids
  security_group_ids = [module.security.alb_security_group_id]
  environment        = var.environment
  
  depends_on = [module.vpc, module.security]
}

# Outputs
output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "eks_cluster_id" {
  description = "EKS Cluster ID"
  value       = module.eks.cluster_id
}

output "eks_cluster_endpoint" {
  description = "EKS Cluster Endpoint"
  value       = module.eks.cluster_endpoint
}

output "rds_endpoint" {
  description = "RDS MySQL Endpoint"
  value       = module.rds.endpoint
  sensitive   = true
}

output "alb_dns_name" {
  description = "Application Load Balancer DNS Name"
  value       = module.alb.dns_name
}

output "alb_zone_id" {
  description = "Application Load Balancer Zone ID"
  value       = module.alb.zone_id
}