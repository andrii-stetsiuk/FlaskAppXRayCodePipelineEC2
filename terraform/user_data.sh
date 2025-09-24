#!/bin/bash

# User Data Script for FlaskAppXRay EC2 Instance
set -e

# Configuration
AWS_REGION="${aws_region}"
AWS_ACCOUNT_ID="${aws_account_id}"
PROJECT_NAME="${project_name}"
ECR_REPOSITORY_URL="${ecr_repository_url}"
REDIS_ENDPOINT="${redis_endpoint}"
REDIS_PORT="${redis_port}"
SERVICE_VERSION="${service_version}"
FLASK_APP_PORT="${flask_app_port}"
LOG_GROUP_NAME="${log_group_name}"

# Update system
yum update -y

# Install Docker
yum install -y docker
systemctl start docker
systemctl enable docker
usermod -a -G docker ec2-user

# Install Docker Compose
curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
chmod +x /usr/local/bin/docker-compose
ln -s /usr/local/bin/docker-compose /usr/bin/docker-compose

# Install AWS CLI v2
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
unzip awscliv2.zip
./aws/install
rm -rf aws awscliv2.zip

# Install CloudWatch agent
yum install -y amazon-cloudwatch-agent

# Login to ECR
aws ecr get-login-password --region $AWS_REGION | docker login --username AWS --password-stdin $AWS_ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com

# Create application directory
mkdir -p /opt/$PROJECT_NAME
cd /opt/$PROJECT_NAME

# Create docker-compose.yml for the application
cat > docker-compose.yml << EOF
version: '3.8'
services:
  flask-app:
    image: $ECR_REPOSITORY_URL:latest
    container_name: $PROJECT_NAME-app
    ports:
      - "$FLASK_APP_PORT:$FLASK_APP_PORT"
    environment:
      - AWS_XRAY_DAEMON_ADDRESS=xray-daemon:2000
      - AWS_XRAY_TRACING_NAME=FlaskApp
      - AWS_REGION=$AWS_REGION
      - REDIS_HOST=$REDIS_ENDPOINT
      - REDIS_PORT=$REDIS_PORT
      - REDIS_DB=0
      - SERVICE_VERSION=$SERVICE_VERSION
    depends_on:
      - xray-daemon
    restart: unless-stopped
    logging:
      driver: awslogs
      options:
        awslogs-group: $LOG_GROUP_NAME
        awslogs-region: $AWS_REGION
        awslogs-stream-prefix: ec2-\$(hostname)

  xray-daemon:
    image: amazon/aws-xray-daemon:3.3.13
    container_name: $PROJECT_NAME-xray
    ports:
      - "2000:2000/udp"
    environment:
      - AWS_REGION=$AWS_REGION
    command: ["-o", "-n", "$AWS_REGION"]
    restart: unless-stopped
    logging:
      driver: awslogs
      options:
        awslogs-group: $LOG_GROUP_NAME
        awslogs-region: $AWS_REGION
        awslogs-stream-prefix: xray-\$(hostname)
EOF

# Create systemd service for the application
cat > /etc/systemd/system/$PROJECT_NAME.service << EOF
[Unit]
Description=FlaskAppXRay Docker Compose
Requires=docker.service
After=docker.service

[Service]
Type=oneshot
RemainAfterExit=yes
WorkingDirectory=/opt/$PROJECT_NAME
ExecStart=/usr/local/bin/docker-compose up -d
ExecStop=/usr/local/bin/docker-compose down
TimeoutStartSec=0

[Install]
WantedBy=multi-user.target
EOF

# Enable and start the service
systemctl enable $PROJECT_NAME.service

# Create CloudWatch agent configuration
cat > /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json << EOF
{
  "logs": {
    "logs_collected": {
      "files": {
        "collect_list": [
          {
            "file_path": "/var/log/messages",
            "log_group_name": "$LOG_GROUP_NAME",
            "log_stream_name": "system-\$(hostname)"
          }
        ]
      }
    }
  },
  "metrics": {
    "namespace": "CWAgent",
    "metrics_collected": {
      "cpu": {
        "measurement": [
          "cpu_usage_idle",
          "cpu_usage_iowait",
          "cpu_usage_user",
          "cpu_usage_system"
        ],
        "metrics_collection_interval": 60
      },
      "disk": {
        "measurement": [
          "used_percent"
        ],
        "metrics_collection_interval": 60,
        "resources": [
          "*"
        ]
      },
      "diskio": {
        "measurement": [
          "io_time",
          "read_bytes",
          "write_bytes",
          "reads",
          "writes"
        ],
        "metrics_collection_interval": 60,
        "resources": [
          "*"
        ]
      },
      "mem": {
        "measurement": [
          "mem_used_percent"
        ],
        "metrics_collection_interval": 60
      }
    }
  }
}
EOF

# Start CloudWatch agent
/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
  -a fetch-config \
  -m ec2 \
  -c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json \
  -s

# Wait for ECR repository to be ready
sleep 30

# Pull and start the application
docker-compose pull
systemctl start $PROJECT_NAME.service

# Create health check script
cat > /opt/$PROJECT_NAME/health_check.sh << EOF
#!/bin/bash
curl -f http://localhost:$FLASK_APP_PORT/api/health || exit 1
EOF

chmod +x /opt/$PROJECT_NAME/health_check.sh

# Create cron job for health monitoring
echo "*/5 * * * * /opt/$PROJECT_NAME/health_check.sh" | crontab -

# Log completion
echo "$(date): FlaskAppXRay setup completed successfully" >> /var/log/user-data.log
