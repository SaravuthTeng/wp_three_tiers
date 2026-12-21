# ==============================================================================
# 1. EFS PERSISTENT STORAGE (For wp-content uploads, themes & plugins)
# ==============================================================================
resource "aws_security_group" "efs_sg" {
  name        = "${var.environment}-efs-sg"
  vpc_id      = aws_vpc.vpc_three_tier.id
  description = "Allow NFS traffic from WordPress ECS tasks"

  tags = {
    Name = "${var.environment}-efs-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "efs_from_private" {
  security_group_id            = aws_security_group.efs_sg.id
  referenced_security_group_id = aws_security_group.private_sg.id
  from_port                    = 2049
  to_port                      = 2049
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "efs_outbound" {
  security_group_id = aws_security_group.efs_sg.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_efs_file_system" "wp_content" {
  creation_token = "${var.environment}-wp-content"
  encrypted      = true

  tags = {
    Name = "${var.environment}-wp-efs"
  }
}

resource "aws_efs_mount_target" "wp_content" {
  file_system_id  = aws_efs_file_system.wp_content.id
  subnet_id       = aws_subnet.private_subnet.id
  security_groups = [aws_security_group.efs_sg.id]
}

