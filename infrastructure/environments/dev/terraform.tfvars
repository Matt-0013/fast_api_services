# Development Environment Configuration
# Terraform variables for the development environment

# Environment settings
environment = "dev"
project_name = "devops-microservices"
aws_region = "us-west-2"

# Network configuration
vpc_cidr = "10.0.0.0/16"
availability_zones = ["us-west-2a", "us-west-2b"]
public_subnet_cidrs = ["10.0.1.0/24", "10.0.2.0/24"]
private_subnet_cidrs = ["10.0.10.0/24", "10.0.20.0/24"]

# EC2 configuration
instance_type = "t3.micro"  # Free tier eligible
key_pair_name = "devops-keypair"  # Make sure this key pair exists

# RDS configuration
db_instance_class = "db.t3.micro"  # Free tier eligible
db_name = "microservicesdb"
db_username = "dbadmin"
# db_password will be auto-generated for security

# Cost optimization for development
enable_spot_instances = false
enable_monitoring = true
log_retention_days = 7

# RDS settings for development
backup_retention_period = 3
deletion_protection = false
skip_final_snapshot = true
enable_performance_insights = false
create_read_replica = false
replica_instance_class = "db.t3.micro"

# TLS/HTTPS settings for development
create_acm_certificate = false
domain_name = ""
hosted_zone_id = ""

# Tags
common_tags = {
  Environment = "dev"
  Project = "DevOps-Microservices"
  ManagedBy = "Terraform"
  Owner = "DevOps-Team"
  CostCenter = "Development"
}