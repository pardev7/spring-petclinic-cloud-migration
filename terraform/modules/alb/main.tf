# Application Load Balancer Module for Spring PetClinic

# ALB
resource "aws_lb" "this" {
  name               = "${var.environment}-petclinic-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = var.security_group_ids
  subnets            = var.public_subnet_ids

  enable_deletion_protection = var.environment == "prod" ? true : false

  tags = merge(var.tags, {
    Name = "${var.environment}-petclinic-alb"
  })
}

# Target Group
resource "aws_lb_target_group" "this" {
  name     = "${var.environment}-petclinic-tg"
  port     = 8080
  protocol = "HTTP"
  vpc_id   = data.aws_vpc.this.id

  health_check {
    enabled             = true
    healthy_threshold   = 2
    unhealthy_threshold = 2
    timeout             = 5
    interval            = 30
    path                = "/actuator/health"
    matcher             = "200"
    port                = "traffic-port"
    protocol            = "HTTP"
  }

  tags = merge(var.tags, {
    Name = "${var.environment}-petclinic-tg"
  })
}

# HTTP Listener
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.this.arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type = "redirect"

    redirect {
      port        = "443"
      protocol    = "HTTPS"
      status_code = "HTTP_301"
    }
  }
}

# HTTPS Listener (with self-signed certificate for demo)
resource "aws_lb_listener" "https" {
  load_balancer_arn = aws_lb.this.arn
  port              = "443"
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS-1-2-2017-01"
  certificate_arn   = aws_acm_certificate.this.arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.this.arn
  }
}

# ACM Certificate (self-signed for demo)
resource "aws_acm_certificate" "this" {
  domain_name       = "petclinic.local"
  validation_method = "DNS"

  tags = merge(var.tags, {
    Name = "${var.environment}-petclinic-cert"
  })

  lifecycle {
    create_before_destroy = true
  }
}

# Data source for VPC
data "aws_vpc" "this" {
  id = var.vpc_id
}