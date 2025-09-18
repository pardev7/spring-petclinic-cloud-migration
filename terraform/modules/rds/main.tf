# RDS MySQL Module for Spring PetClinic

# DB Subnet Group
resource "aws_db_subnet_group" "this" {
  name       = "${var.environment}-petclinic-db-subnet-group"
  subnet_ids = var.private_subnet_ids

  tags = merge(var.tags, {
    Name = "${var.environment}-petclinic-db-subnet-group"
  })
}

# DB Parameter Group
resource "aws_db_parameter_group" "this" {
  family = "mysql8.0"
  name   = "${var.environment}-petclinic-mysql-params"

  parameter {
    name  = "innodb_buffer_pool_size"
    value = "{DBInstanceClassMemory*3/4}"
  }

  parameter {
    name  = "max_connections"
    value = "100"
  }

  tags = var.tags
}

# RDS MySQL Instance
resource "aws_db_instance" "this" {
  identifier = "${var.environment}-petclinic-mysql"

  # Engine
  engine         = "mysql"
  engine_version = "8.0.35"

  # Instance
  instance_class    = var.db_instance_class
  allocated_storage = var.db_allocated_storage
  storage_type      = "gp2"
  storage_encrypted = true

  # Database
  db_name  = var.db_name
  username = var.db_username
  password = var.db_password

  # Network
  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = var.security_group_ids
  publicly_accessible    = false

  # Backup
  backup_retention_period = 7
  backup_window          = "03:00-04:00"
  maintenance_window     = "sun:04:00-sun:05:00"

  # Monitoring
  monitoring_interval = 60
  monitoring_role_arn = aws_iam_role.rds_enhanced_monitoring.arn

  # Performance Insights
  performance_insights_enabled = true
  performance_insights_retention_period = 7

  # Deletion protection
  deletion_protection = var.environment == "prod" ? true : false
  skip_final_snapshot = var.environment == "prod" ? false : true

  # Parameter group
  parameter_group_name = aws_db_parameter_group.this.name

  tags = merge(var.tags, {
    Name = "${var.environment}-petclinic-mysql"
  })

  depends_on = [aws_db_subnet_group.this]
}

# IAM Role for Enhanced Monitoring
resource "aws_iam_role" "rds_enhanced_monitoring" {
  name = "${var.environment}-petclinic-rds-monitoring-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "monitoring.rds.amazonaws.com"
        }
      }
    ]
  })

  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "rds_enhanced_monitoring" {
  role       = aws_iam_role.rds_enhanced_monitoring.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonRDSEnhancedMonitoringRole"
}

# DB Snapshot (for production)
resource "aws_db_snapshot" "this" {
  count = var.environment == "prod" ? 1 : 0

  db_instance_identifier = aws_db_instance.this.id
  db_snapshot_identifier = "${var.environment}-petclinic-mysql-snapshot-${formatdate("YYYY-MM-DD-hhmm", timestamp())}"

  tags = var.tags
}