# Production Environment Configuration
# Terraform variables for the production environment

# Environment settings
environment = "prod"
project_name = "devops-microservices"
aws_region = "us-west-2"

# SSH Security - Restrict to your organization's IP ranges
allowed_ssh_cidrs = ["203.0.113.0/24", "198.51.100.0/24"]  # Replace with your actual office/admin IP ranges

# Network configuration
vpc_cidr = "10.1.0.0/16"
availability_zones = ["us-west-2a", "us-west-2b", "us-west-2c"]
public_subnet_cidrs = ["10.1.1.0/24", "10.1.2.0/24", "10.1.3.0/24"]
private_subnet_cidrs = ["10.1.10.0/24", "10.1.20.0/24", "10.1.30.0/24"]

# EC2 configuration
instance_type = "t3.small"  # Production instance type
key_pair_name = "devops-prod-keypair"

# RDS configuration
db_instance_class = "db.t3.small"
db_name = "microservicesdb"
db_username = "dbadmin"
# db_password should be set via environment variable or prompt

# Production settings
enable_spot_instances = false
enable_monitoring = true
log_retention_days = 30

# RDS settings for production
backup_retention_period = 30
deletion_protection = true
skip_final_snapshot = false
enable_performance_insights = true
create_read_replica = true
replica_instance_class = "db.t3.small"

# TLS/HTTPS settings for production
create_acm_certificate = true
domain_name = "api.yourcompany.com"  # Replace with your actual domain
hosted_zone_id = "Z1234567890ABC"  # Replace with your Route53 hosted zone ID

# Tags
common_tags = {
  Environment = "prod"
  Project = "DevOps-Microservices"
  ManagedBy = "Terraform"
  Owner = "DevOps-Team"
  CostCenter = "Production"
  Backup = "Required"
  Monitoring = "Critical"
}