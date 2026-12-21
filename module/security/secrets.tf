
### Secret Manager store password in rotation with plaintext in ecs task

 resource "aws_secretsmanager_secret" "wordpress_db_password" {
  name                    = "${var.environment}-wordpress-db-password"
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "wordpress_db_password" {
  secret_id     = aws_secretsmanager_secret.wordpress_db_password.id
  secret_string = var.db_password
}


