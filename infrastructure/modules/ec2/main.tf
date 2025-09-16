# EC2 Module - Creates EC2 instances and load balancer for microservices
# Provides application servers and load balancing

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# Data source for latest Amazon Linux 2 AMI
data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# IAM role for EC2 instances
resource "aws_iam_role" "ec2_role" {
  name = "${var.project_name}-${var.environment}-ec2-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })

  tags = var.tags
}

# IAM policy for EC2 instances (CloudWatch, SSM, S3)
resource "aws_iam_role_policy" "ec2_policy" {
  name = "${var.project_name}-${var.environment}-ec2-policy"
  role = aws_iam_role.ec2_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "cloudwatch:PutMetricData",
          "cloudwatch:GetMetricStatistics",
          "cloudwatch:ListMetrics",
          "logs:PutLogEvents",
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:DescribeLogStreams"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "ssm:GetParameter",
          "ssm:GetParameters",
          "ssm:GetParametersByPath"
        ]
        Resource = "arn:aws:ssm:*:*:parameter/${var.project_name}/*"
      },
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject"
        ]
        Resource = "arn:aws:s3:::${var.project_name}-*/*"
      }
    ]
  })
}

# Instance profile for EC2 instances
resource "aws_iam_instance_profile" "ec2_profile" {
  name = "${var.project_name}-${var.environment}-ec2-profile"
  role = aws_iam_role.ec2_role.name

  tags = var.tags
}

# User data script for microservices setup
locals {
  user_data_script = base64encode(templatefile("${path.module}/user-data.sh", {
    project_name = var.project_name
    environment  = var.environment
  }))
}

# Launch template for User Service
resource "aws_launch_template" "user_service" {
  name_prefix   = "${var.project_name}-${var.environment}-user-service-"
  image_id      = data.aws_ami.amazon_linux.id
  instance_type = var.instance_type
  key_name      = var.key_pair_name

  vpc_security_group_ids = [
    var.app_security_group_id
  ]

  iam_instance_profile {
    name = aws_iam_instance_profile.ec2_profile.name
  }

  user_data = local.user_data_script

  monitoring {
    enabled = var.enable_monitoring
  }

  tag_specifications {
    resource_type = "instance"
    tags = merge(var.tags, {
      Name    = "${var.project_name}-${var.environment}-user-service"
      Service = "user-service"
    })
  }

  tags = merge(var.tags, {
    Name = "${var.project_name}-${var.environment}-user-service-lt"
  })

  lifecycle {
    create_before_destroy = true
  }
}

# Launch template for Order Service
resource "aws_launch_template" "order_service" {
  name_prefix   = "${var.project_name}-${var.environment}-order-service-"
  image_id      = data.aws_ami.amazon_linux.id
  instance_type = var.instance_type
  key_name      = var.key_pair_name

  vpc_security_group_ids = [
    var.app_security_group_id
  ]

  iam_instance_profile {
    name = aws_iam_instance_profile.ec2_profile.name
  }

  user_data = local.user_data_script

  monitoring {
    enabled = var.enable_monitoring
  }

  tag_specifications {
    resource_type = "instance"
    tags = merge(var.tags, {
      Name    = "${var.project_name}-${var.environment}-order-service"
      Service = "order-service"
    })
  }

  tags = merge(var.tags, {
    Name = "${var.project_name}-${var.environment}-order-service-lt"
  })

  lifecycle {
    create_before_destroy = true
  }
}

# Auto Scaling Group for User Service
resource "aws_autoscaling_group" "user_service" {
  name                = "${var.project_name}-${var.environment}-user-service-asg"
  vpc_zone_identifier = var.private_subnet_ids
  target_group_arns   = [aws_lb_target_group.user_service.arn]
  health_check_type   = "ELB"
  health_check_grace_period = 300

  min_size         = 1
  max_size         = 3
  desired_capacity = 1

  launch_template {
    id      = aws_launch_template.user_service.id
    version = "$Latest"
  }

  tag {
    key                 = "Name"
    value               = "${var.project_name}-${var.environment}-user-service"
    propagate_at_launch = true
  }

  tag {
    key                 = "Service"
    value               = "user-service"
    propagate_at_launch = true
  }

  dynamic "tag" {
    for_each = var.tags
    content {
      key                 = tag.key
      value               = tag.value
      propagate_at_launch = true
    }
  }
}

# Auto Scaling Group for Order Service
resource "aws_autoscaling_group" "order_service" {
  name                = "${var.project_name}-${var.environment}-order-service-asg"
  vpc_zone_identifier = var.private_subnet_ids
  target_group_arns   = [aws_lb_target_group.order_service.arn]
  health_check_type   = "ELB"
  health_check_grace_period = 300

  min_size         = 1
  max_size         = 3
  desired_capacity = 1

  launch_template {
    id      = aws_launch_template.order_service.id
    version = "$Latest"
  }

  tag {
    key                 = "Name"
    value               = "${var.project_name}-${var.environment}-order-service"
    propagate_at_launch = true
  }

  tag {
    key                 = "Service"
    value               = "order-service"
    propagate_at_launch = true
  }

  dynamic "tag" {
    for_each = var.tags
    content {
      key                 = tag.key
      value               = tag.value
      propagate_at_launch = true
    }
  }
}

# Application Load Balancer
resource "aws_lb" "main" {
  name               = "${var.project_name}-${var.environment}-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [var.web_security_group_id]
  subnets            = var.public_subnet_ids

  enable_deletion_protection = false

  tags = merge(var.tags, {
    Name = "${var.project_name}-${var.environment}-alb"
  })
}

# Target group for User Service
resource "aws_lb_target_group" "user_service" {
  name     = "${var.project_name}-${var.environment}-user-tg"
  port     = 8001
  protocol = "HTTP"
  vpc_id   = var.vpc_id

  health_check {
    enabled             = true
    healthy_threshold   = 2
    interval            = 30
    matcher             = "200"
    path                = "/health"
    port                = "traffic-port"
    protocol            = "HTTP"
    timeout             = 5
    unhealthy_threshold = 2
  }

  tags = merge(var.tags, {
    Name = "${var.project_name}-${var.environment}-user-tg"
  })
}

# Target group for Order Service
resource "aws_lb_target_group" "order_service" {
  name     = "${var.project_name}-${var.environment}-order-tg"
  port     = 8002
  protocol = "HTTP"
  vpc_id   = var.vpc_id

  health_check {
    enabled             = true
    healthy_threshold   = 2
    interval            = 30
    matcher             = "200"
    path                = "/health"
    port                = "traffic-port"
    protocol            = "HTTP"
    timeout             = 5
    unhealthy_threshold = 2
  }

  tags = merge(var.tags, {
    Name = "${var.project_name}-${var.environment}-order-tg"
  })
}

# Target Tracking Scaling Policy for User Service
resource "aws_autoscaling_policy" "user_service_cpu_policy" {
  name               = "${var.project_name}-${var.environment}-user-service-cpu-policy"
  policy_type        = "TargetTrackingScaling"
  autoscaling_group_name = aws_autoscaling_group.user_service.name

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }
    target_value = 70.0
  }
}

# Target Tracking Scaling Policy for Order Service
resource "aws_autoscaling_policy" "order_service_cpu_policy" {
  name               = "${var.project_name}-${var.environment}-order-service-cpu-policy"
  policy_type        = "TargetTrackingScaling"
  autoscaling_group_name = aws_autoscaling_group.order_service.name

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }
    target_value = 70.0
  }
}

# CloudWatch Alarms
resource "aws_cloudwatch_metric_alarm" "user_service_high_cpu" {
  alarm_name          = "${var.project_name}-${var.environment}-user-service-high-cpu"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = "300"
  statistic           = "Average"
  threshold           = "80"
  alarm_description   = "This metric monitors user service CPU utilization"
  alarm_actions       = []

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.user_service.name
  }

  tags = var.tags
}

resource "aws_cloudwatch_metric_alarm" "order_service_high_cpu" {
  alarm_name          = "${var.project_name}-${var.environment}-order-service-high-cpu"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = "300"
  statistic           = "Average"
  threshold           = "80"
  alarm_description   = "This metric monitors order service CPU utilization"
  alarm_actions       = []

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.order_service.name
  }

  tags = var.tags
}

# ACM Certificate for HTTPS (optional)
resource "aws_acm_certificate" "main" {
  count             = var.create_acm_certificate ? 1 : 0
  domain_name       = var.domain_name
  validation_method = "DNS"

  subject_alternative_names = [
    "*.${var.domain_name}"
  ]

  lifecycle {
    create_before_destroy = true
  }

  tags = merge(var.tags, {
    Name = "${var.project_name}-${var.environment}-acm-cert"
  })
}

# Route53 records for ACM certificate validation
resource "aws_route53_record" "cert_validation" {
  for_each = var.create_acm_certificate ? {
    for dvo in aws_acm_certificate.main[0].domain_validation_options : dvo.domain_name => {
      name   = dvo.resource_record_name
      record = dvo.resource_record_value
      type   = dvo.resource_record_type
    }
  } : {}

  allow_overwrite = true
  name            = each.value.name
  records         = [each.value.record]
  ttl             = 60
  type            = each.value.type
  zone_id         = var.hosted_zone_id
}

# ACM certificate validation
resource "aws_acm_certificate_validation" "main" {
  count           = var.create_acm_certificate ? 1 : 0
  certificate_arn = aws_acm_certificate.main[0].arn
  validation_record_fqdns = [for record in aws_route53_record.cert_validation : record.fqdn]

  timeouts {
    create = "5m"
  }
}

# HTTP Listener (redirects to HTTPS when certificate is available)
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type = var.create_acm_certificate ? "redirect" : "forward"
    
    dynamic "redirect" {
      for_each = var.create_acm_certificate ? [1] : []
      content {
        port        = "443"
        protocol    = "HTTPS"
        status_code = "HTTP_301"
      }
    }
    
    dynamic "forward" {
      for_each = var.create_acm_certificate ? [] : [1]
      content {
        target_group {
          arn = aws_lb_target_group.user_service.arn
        }
      }
    }
  }

  tags = merge(var.tags, {
    Name = "${var.project_name}-${var.environment}-alb-http-listener"
  })
}

# HTTPS Listener (only when certificate is available)
resource "aws_lb_listener" "https" {
  count             = var.create_acm_certificate ? 1 : 0
  load_balancer_arn = aws_lb.main.arn
  port              = "443"
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS-1-2-2017-01"
  certificate_arn   = aws_acm_certificate_validation.main[0].certificate_arn

  default_action {
    type = "forward"
    forward {
      target_group {
        arn = aws_lb_target_group.user_service.arn
      }
    }
  }

  tags = merge(var.tags, {
    Name = "${var.project_name}-${var.environment}-alb-https-listener"
  })
}

# HTTP Listener rules for routing (when no HTTPS)
resource "aws_lb_listener_rule" "user_service_http" {
  count        = var.create_acm_certificate ? 0 : 1
  listener_arn = aws_lb_listener.http.arn
  priority     = 100

  action {
    type = "forward"
    forward {
      target_group {
        arn = aws_lb_target_group.user_service.arn
      }
    }
  }

  condition {
    path_pattern {
      values = ["/users*", "/health"]
    }
  }

  tags = merge(var.tags, {
    Name = "${var.project_name}-${var.environment}-user-rule-http"
  })
}

resource "aws_lb_listener_rule" "order_service_http" {
  count        = var.create_acm_certificate ? 0 : 1
  listener_arn = aws_lb_listener.http.arn
  priority     = 200

  action {
    type = "forward"
    forward {
      target_group {
        arn = aws_lb_target_group.order_service.arn
      }
    }
  }

  condition {
    path_pattern {
      values = ["/orders*"]
    }
  }

  tags = merge(var.tags, {
    Name = "${var.project_name}-${var.environment}-order-rule-http"
  })
}

# HTTPS Listener rules for routing (when HTTPS is enabled)
resource "aws_lb_listener_rule" "user_service_https" {
  count        = var.create_acm_certificate ? 1 : 0
  listener_arn = aws_lb_listener.https[0].arn
  priority     = 100

  action {
    type = "forward"
    forward {
      target_group {
        arn = aws_lb_target_group.user_service.arn
      }
    }
  }

  condition {
    path_pattern {
      values = ["/users*", "/health"]
    }
  }

  tags = merge(var.tags, {
    Name = "${var.project_name}-${var.environment}-user-rule-https"
  })
}

resource "aws_lb_listener_rule" "order_service_https" {
  count        = var.create_acm_certificate ? 1 : 0
  listener_arn = aws_lb_listener.https[0].arn
  priority     = 200

  action {
    type = "forward"
    forward {
      target_group {
        arn = aws_lb_target_group.order_service.arn
      }
    }
  }

  condition {
    path_pattern {
      values = ["/orders*"]
    }
  }

  tags = merge(var.tags, {
    Name = "${var.project_name}-${var.environment}-order-rule-https"
  })
}