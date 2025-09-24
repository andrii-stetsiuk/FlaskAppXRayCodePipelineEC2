# ElastiCache Subnet Group
resource "aws_elasticache_subnet_group" "main" {
  name       = "${var.project_name}-redis-subnet-group"
  subnet_ids = aws_subnet.private[*].id

  tags = {
    Name = "${var.project_name}-redis-subnet-group"
  }
}

# ElastiCache Parameter Group
resource "aws_elasticache_parameter_group" "main" {
  family = "redis7.x"
  name   = "${var.project_name}-redis-params"

  parameter {
    name  = "maxmemory-policy"
    value = "allkeys-lru"
  }

  tags = {
    Name = "${var.project_name}-redis-params"
  }
}

# ElastiCache Redis Cluster
resource "aws_elasticache_replication_group" "main" {
  replication_group_id = "${var.project_name}-redis"
  description          = "Redis cluster for Flask App"

  node_type            = var.redis_node_type
  port                 = 6379
  parameter_group_name = aws_elasticache_parameter_group.main.name
  subnet_group_name    = aws_elasticache_subnet_group.main.name
  security_group_ids   = [aws_security_group.redis.id]

  num_cache_clusters = var.redis_num_cache_nodes

  at_rest_encryption_enabled = true
  transit_encryption_enabled = true

  automatic_failover_enabled = var.redis_num_cache_nodes > 1 ? true : false
  multi_az_enabled           = var.redis_num_cache_nodes > 1 ? true : false

  maintenance_window       = "sun:03:00-sun:04:00"
  snapshot_retention_limit = 5
  snapshot_window          = "02:00-03:00"

  apply_immediately = true

  tags = {
    Name = "${var.project_name}-redis"
  }
}

# ElastiCache Redis Auth Token (if transit encryption is enabled)
resource "aws_elasticache_user" "main" {
  user_id       = "${var.project_name}-redis-user"
  user_name     = "default"
  access_string = "on ~* &* +@all"
  engine        = "REDIS"
  passwords     = [var.redis_auth_token]
}

resource "aws_elasticache_user_group" "main" {
  engine        = "REDIS"
  user_group_id = "${var.project_name}-redis-user-group"
  user_ids      = [aws_elasticache_user.main.user_id]
}
