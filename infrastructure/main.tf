# Main Terraform Configuration
# Creates the complete AWS infrastructure for microservices

terraform {
  required_version = ">= 1.0"
  
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
  
  # Remote state configuration for production
  backend "s3" {
    bucket         = "devops-microservices-terraform-state"
    key            = "microservices/terraform.tfstate"
    region         = "us-west-2"
    dynamodb_table = "terraform-state-locks"
    encrypt        = true
  }
}

# Configure AWS Provider
provider "aws" {
  region = var.aws_region
  
  default_tags {
    tags = var.common_tags
  }
}

# Create VPC Module
module "vpc" {
  source = "./modules/vpc"
  
  project_name           = var.project_name
  environment           = var.environment
  vpc_cidr              = var.vpc_cidr
  availability_zones    = var.availability_zones
  public_subnet_cidrs   = var.public_subnet_cidrs
  private_subnet_cidrs  = var.private_subnet_cidrs
  
  tags = var.common_tags
}

# Create Security Groups Module
module "security_groups" {
  source = "./modules/security-groups"
  
  project_name = var.project_name
  environment  = var.environment
  vpc_id       = module.vpc.vpc_id
  
  allowed_ssh_cidrs = var.allowed_ssh_cidrs
  
  tags = var.common_tags
}

# Create EC2 Instances Module
module "ec2" {
  source = "./modules/ec2"
  
  project_name         = var.project_name
  environment         = var.environment
  instance_type       = var.instance_type
  key_pair_name       = var.key_pair_name
  
  vpc_id                    = module.vpc.vpc_id
  public_subnet_ids         = module.vpc.public_subnet_ids
  private_subnet_ids        = module.vpc.private_subnet_ids
  web_security_group_id     = module.security_groups.web_security_group_id
  app_security_group_id     = module.security_groups.app_security_group_id
  
  enable_monitoring    = var.enable_monitoring
  enable_spot_instances = var.enable_spot_instances
  
  # TLS/HTTPS Configuration
  create_acm_certificate = var.create_acm_certificate
  domain_name           = var.domain_name
  hosted_zone_id        = var.hosted_zone_id
  
  tags = var.common_tags
}

# Create RDS Module
module "rds" {
  source = "./modules/rds"
  
  project_name      = var.project_name
  environment      = var.environment
  db_instance_class = var.db_instance_class
  db_name          = var.db_name
  db_username      = var.db_username
  db_password      = var.db_password
  
  vpc_id                = module.vpc.vpc_id
  private_subnet_ids    = module.vpc.private_subnet_ids
  db_security_group_id  = module.security_groups.db_security_group_id
  
  # Environment-specific RDS settings
  backup_retention_period    = var.backup_retention_period
  deletion_protection       = var.deletion_protection
  skip_final_snapshot      = var.skip_final_snapshot
  enable_performance_insights = var.enable_performance_insights
  enable_monitoring        = var.enable_monitoring
  create_read_replica      = var.create_read_replica
  replica_instance_class   = var.replica_instance_class
  
  tags = var.common_tags
}

# Create monitoring and logging resources
resource "aws_cloudwatch_log_group" "microservices" {
  name              = "/aws/ec2/${var.project_name}-${var.environment}"
  retention_in_days = var.log_retention_days
  
  tags = merge(var.common_tags, {
    Name = "${var.project_name}-${var.environment}-logs"
  })
}

# Create S3 bucket for application assets (optional)
resource "aws_s3_bucket" "app_assets" {
  bucket = "${var.project_name}-${var.environment}-assets-${random_string.bucket_suffix.result}"
  
  tags = merge(var.common_tags, {
    Name = "${var.project_name}-${var.environment}-assets"
  })
}

resource "aws_s3_bucket_versioning" "app_assets" {
  bucket = aws_s3_bucket.app_assets.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "app_assets" {
  bucket = aws_s3_bucket.app_assets.id
  
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "random_string" "bucket_suffix" {
  length  = 8
  special = false
  upper   = false
}