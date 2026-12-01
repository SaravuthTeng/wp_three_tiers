# ==============================================================================
# 3. APPLICATION LOAD BALANCER (Public Tier -> public_sg)
# ==============================================================================
resource "aws_lb" "wordpress" {
  name               = "${var.environment}-wp-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.public_sg.id]
  subnets = [
    aws_subnet.public_subnet.id,
    aws_subnet.public_subnet_az2.id
  ]

  tags = {
    Name = "${var.environment}-wp-alb"
  }
}

resource "aws_lb_target_group" "wordpress" {
  name        = "${var.environment}-wp-tg"
  port        = var.app_port
  protocol    = "HTTP"
  vpc_id      = aws_vpc.vpc_three_tier.id
  target_type = "ip"

  health_check {
    path                = "/wp-admin/install.php"
    matcher             = "200,302"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.wordpress.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.wordpress.arn
  }
}
