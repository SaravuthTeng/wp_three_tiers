# ==============================================================================
# 1. Cloudwatch
# ==============================================================================

resource "aws_cloudwatch_log_group" "wordpress" {
  name              = "/ecs/${var.environment}-wordpress"
  retention_in_days = 7

  tags = {
    Name = "${var.environment}-wp-logs"
  }
}
# ==============================================================================
# 2. ECS FARGATE CLUSTER, TASK DEFINITION & SERVICE (Private Tier -> private_sg)
# ==============================================================================
resource "aws_ecs_cluster" "main" {
  name = "${var.environment}-wordpress-cluster"
}

resource "aws_ecs_task_definition" "wordpress" {
  family                   = "${var.environment}-wordpress-task"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = "512"
  memory                   = "1024"
  execution_role_arn       = aws_iam_role.ecs_task_execution_role.arn

  volume {
    name = "wp-content"
    efs_volume_configuration {
      file_system_id     = aws_efs_file_system.wp_content.id
      transit_encryption = "ENABLED"
    }
  }

  container_definitions = jsonencode([{
    name      = "wordpress"
    image     = "wordpress:latest"
    essential = true
    portMappings = [{
      containerPort = var.app_port
      hostPort      = var.app_port
      protocol      = "tcp"
    }]
    environment = [
      # UPDATE THESE 4 VALUES TO MATCH YOUR RDS RESOURCE NAME:
      { name = "$WORDPRESS_DB_HOST", value = aws_db_instance.wordpress_db.endpoint },
      { name = "WORDPRESS_DB_USER", value = aws_db_instance.wordpress_db.username },
      { name = "WORDPRESS_DB_PASSWORD", value = var.db_password },
      { name = "WORDPRESS_DB_NAME", value = aws_db_instance.wordpress_db.db_name }
    ]
    mountPoints = [{
      sourceVolume  = "wp-content"
      containerPath = "/var/www/html/wp-content"
      readOnly      = false
    }]
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        "awslogs-group"         = aws_cloudwatch_log_group.wordpress.name
        "awslogs-region"        = var.aws_region
        "awslogs-stream-prefix" = "wp"
      }
    }
  }])
}

resource "aws_ecs_service" "wordpress" {
  name            = "${var.environment}-wordpress-service"
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.wordpress.arn
  desired_count   = 1
  launch_type     = "FARGATE"

  network_configuration {
    subnets          = [aws_subnet.private_subnet.id]
    security_groups  = [aws_security_group.private_sg.id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.wordpress.arn
    container_name   = "wordpress"
    container_port   = var.app_port
  }

  depends_on = [aws_lb_listener.http, aws_efs_mount_target.wp_content]
}
