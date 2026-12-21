# ==============================================================================
# S3 STORAGE (For wp-content uploads, themes & plugins) Cost effective
# ==============================================================================

#### 1 Security Group

resource "aws_security_group" "s3_sg" {
  name        = "${var.environment}-s3-sg"
  vpc_id      = aws_vpc.vpc_three_tier.id
  description = "Allow S3 traffic from WordPress ECS tasks"

  tags = {
    Name = "${var.environment}-s3-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "s3_from_private" {
  security_group_id            = aws_security_group.s3_sg.id
  referenced_security_group_id = aws_security_group.private_sg.id
  from_port                    = 2049
  to_port                      = 2049
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "s3_outbound" {
  security_group_id = aws_security_group.s3_sg.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

##### 2. S3 bucket to store data from wordpress contianer 

resource "aws_s3_bucket" "wp_content" {
  bucket = "${var.environment}-wp-content-s3files"
  force_destroy = true
  tags = {
    Name = "${var.environment}-wp-s3-bucket"
  }
}

resource "aws_s3_bucket_versioning" "wp_content" {
bucket = aws_s3_bucket.wp_content.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3files_file_system" "wp_content" {
  bucket = aws_s3_bucket.wp_content.arn
  role_arn = aws_iam_role.s3_files_service_role.arn
  
  tags = {
    Name = "${var.environment}-wp-s3"
  }
  
  depends_on = [
    aws_s3_bucket_versioning.wp_content,
    aws_iam_role_policy.s3_files_service_policy
  ]
}

resource "aws_s3files_mount_target" "wp_content" {
  file_system_id  = aws_s3files_file_system.wp_content.id
  subnet_id       = aws_subnet.private_subnet.id
  security_groups = [aws_security_group.s3_sg.id]
}

resource "aws_s3files_access_point" "wp_content" {
  file_system_id = aws_s3files_file_system.wp_content.id

  posix_user {
    uid = 33
    gid = 33
  }

  root_directory {
    path = "/wp-content"
    creation_permissions {
      owner_uid   = 33
      owner_gid   = 33
      permissions = "0755"
    }
  }

  tags = {
    Name = "${var.environment}-wp-s3-ap"
  }
}

#### IAM Role allowing S3 Files to read/write to your S3 bucket

resource "aws_iam_role" "s3_files_service_role" {
  name = "${var.environment}-s3-files-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "elasticfilesystem.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}





resource "aws_iam_role_policy" "s3_files_service_policy" {
  name = "${var.environment}-s3-files-policy"
  role = aws_iam_role.s3_files_service_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "s3:GetObject",
        "s3:GetObjectVersion",
        "s3:PutObject",
        "s3:DeleteObject",
        "s3:ListBucket",
        "s3:GetBucketLocation",
        "s3:GetBucketVersioning"
      ]
      Resource = [
        aws_s3_bucket.wp_content.arn,
        "${aws_s3_bucket.wp_content.arn}/*"
      ]
    }]
  })
}

