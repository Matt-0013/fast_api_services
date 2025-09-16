# EC2 Module Outputs

output "user_service_asg_name" {
  description = "Name of the User Service Auto Scaling Group"
  value       = aws_autoscaling_group.user_service.name
}

output "order_service_asg_name" {
  description = "Name of the Order Service Auto Scaling Group"
  value       = aws_autoscaling_group.order_service.name
}

output "user_service_asg_arn" {
  description = "ARN of the User Service Auto Scaling Group"
  value       = aws_autoscaling_group.user_service.arn
}

output "order_service_asg_arn" {
  description = "ARN of the Order Service Auto Scaling Group"
  value       = aws_autoscaling_group.order_service.arn
}

output "load_balancer_dns" {
  description = "DNS name of the Application Load Balancer"
  value       = aws_lb.main.dns_name
}

output "load_balancer_zone_id" {
  description = "Zone ID of the Application Load Balancer"
  value       = aws_lb.main.zone_id
}

output "load_balancer_arn" {
  description = "ARN of the Application Load Balancer"
  value       = aws_lb.main.arn
}

output "user_service_target_group_arn" {
  description = "ARN of the User Service target group"
  value       = aws_lb_target_group.user_service.arn
}

output "order_service_target_group_arn" {
  description = "ARN of the Order Service target group"
  value       = aws_lb_target_group.order_service.arn
}

output "iam_role_arn" {
  description = "ARN of the EC2 IAM role"
  value       = aws_iam_role.ec2_role.arn
}

output "iam_instance_profile_name" {
  description = "Name of the EC2 instance profile"
  value       = aws_iam_instance_profile.ec2_profile.name
}

# TLS/HTTPS Outputs
output "acm_certificate_arn" {
  description = "ARN of the ACM certificate (if created)"
  value       = var.create_acm_certificate ? aws_acm_certificate_validation.main[0].certificate_arn : null
}

output "acm_certificate_domain_validation_options" {
  description = "Domain validation options for the ACM certificate"
  value       = var.create_acm_certificate ? aws_acm_certificate.main[0].domain_validation_options : []
}

output "https_listener_arn" {
  description = "ARN of the HTTPS listener (if created)"
  value       = var.create_acm_certificate ? aws_lb_listener.https[0].arn : null
}