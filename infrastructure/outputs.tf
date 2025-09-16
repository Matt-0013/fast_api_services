# Terraform Outputs
# Expose important resource information for use by other systems

# VPC Outputs
output "vpc_id" {
  description = "ID of the VPC"
  value       = module.vpc.vpc_id
}

output "vpc_cidr_block" {
  description = "CIDR block of the VPC"
  value       = module.vpc.vpc_cidr_block
}

output "public_subnet_ids" {
  description = "List of public subnet IDs"
  value       = module.vpc.public_subnet_ids
}

output "private_subnet_ids" {
  description = "List of private subnet IDs"
  value       = module.vpc.private_subnet_ids
}

output "internet_gateway_id" {
  description = "ID of the Internet Gateway"
  value       = module.vpc.internet_gateway_id
}

output "nat_gateway_ids" {
  description = "List of NAT Gateway IDs"
  value       = module.vpc.nat_gateway_ids
}

# Security Group Outputs
output "web_security_group_id" {
  description = "ID of the web security group"
  value       = module.security_groups.web_security_group_id
}

output "app_security_group_id" {
  description = "ID of the app security group"
  value       = module.security_groups.app_security_group_id
}

output "db_security_group_id" {
  description = "ID of the database security group"
  value       = module.security_groups.db_security_group_id
}

output "ssh_security_group_id" {
  description = "ID of the SSH security group"
  value       = module.security_groups.ssh_security_group_id
}

# EC2 Outputs
output "user_service_asg_name" {
  description = "Name of the User Service Auto Scaling Group"
  value       = module.ec2.user_service_asg_name
}

output "order_service_asg_name" {
  description = "Name of the Order Service Auto Scaling Group"
  value       = module.ec2.order_service_asg_name
}

output "user_service_asg_arn" {
  description = "ARN of the User Service Auto Scaling Group"
  value       = module.ec2.user_service_asg_arn
}

output "order_service_asg_arn" {
  description = "ARN of the Order Service Auto Scaling Group"
  value       = module.ec2.order_service_asg_arn
}

output "load_balancer_dns" {
  description = "DNS name of the Application Load Balancer"
  value       = module.ec2.load_balancer_dns
}

output "load_balancer_zone_id" {
  description = "Zone ID of the Application Load Balancer"
  value       = module.ec2.load_balancer_zone_id
}

# RDS Outputs
output "rds_endpoint" {
  description = "RDS instance endpoint"
  value       = module.rds.rds_endpoint
  sensitive   = true
}

output "rds_port" {
  description = "RDS instance port"
  value       = module.rds.rds_port
}

output "rds_db_name" {
  description = "RDS database name"
  value       = module.rds.rds_db_name
}

output "rds_username" {
  description = "RDS master username"
  value       = module.rds.rds_username
  sensitive   = true
}

# Infrastructure Information
output "s3_bucket_name" {
  description = "Name of the S3 bucket for application assets"
  value       = aws_s3_bucket.app_assets.bucket
}

output "cloudwatch_log_group" {
  description = "CloudWatch log group name"
  value       = aws_cloudwatch_log_group.microservices.name
}

# Environment Information
output "environment" {
  description = "Environment name"
  value       = var.environment
}

output "aws_region" {
  description = "AWS region"
  value       = var.aws_region
}

# Connection Strings and URLs
output "database_url" {
  description = "Database connection URL for applications"
  value       = module.rds.database_url
  sensitive   = true
}

output "user_service_url" {
  description = "User Service URL via Load Balancer"
  value       = var.create_acm_certificate && var.domain_name != "" ? "https://${var.domain_name}/users" : "http://${module.ec2.load_balancer_dns}/users"
}

output "order_service_url" {
  description = "Order Service URL via Load Balancer"
  value       = var.create_acm_certificate && var.domain_name != "" ? "https://${var.domain_name}/orders" : "http://${module.ec2.load_balancer_dns}/orders"
}

output "application_urls" {
  description = "All application service URLs"
  value = {
    user_service  = var.create_acm_certificate && var.domain_name != "" ? "https://${var.domain_name}/users" : "http://${module.ec2.load_balancer_dns}/users"
    order_service = var.create_acm_certificate && var.domain_name != "" ? "https://${var.domain_name}/orders" : "http://${module.ec2.load_balancer_dns}/orders"
    load_balancer = var.create_acm_certificate && var.domain_name != "" ? "https://${var.domain_name}" : "http://${module.ec2.load_balancer_dns}"
    health_check  = var.create_acm_certificate && var.domain_name != "" ? "https://${var.domain_name}/health" : "http://${module.ec2.load_balancer_dns}/health"
  }
}