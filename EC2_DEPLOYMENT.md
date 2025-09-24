# FlaskAppXRay EC2 Deployment Guide

Цей посібник описує розгортання Flask додатку на AWS EC2 з Auto Scaling та CodePipeline.

## 🏗️ Архітектура EC2

### Основні компоненти

- **EC2 Auto Scaling Group** - автоматичне масштабування інстансів
- **Launch Template** - конфігурація нових інстансів
- **User Data Script** - автоматичне налаштування при запуску
- **Application Load Balancer** - розподіл навантаження
- **ElastiCache Redis** - кешування та сесії
- **AWS X-Ray** - трейсинг та моніторинг

### Переваги EC2 над ECS

- **Більше контролю** над інфраструктурою
- **Менша вартість** для малих навантажень
- **Простота налагодження** та моніторингу
- **Гнучкість** в налаштуванні
- **SSH доступ** для діагностики

## 🚀 Швидкий старт

### 1. Підготовка

```bash
# Клонуйте репозиторій
git clone <your-repo-url>
cd FlaskAppXRay

# Налаштуйте AWS credentials
aws configure
```

### 2. Налаштування змінних

```bash
# Створіть terraform.tfvars
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
```

Відредагуйте `terraform.tfvars`:

```hcl
# AWS Configuration
aws_region     = "eu-central-1"
aws_account_id = "123456789012"

# EC2 Configuration
ec2_instance_type    = "t3.micro"
ec2_min_size         = 2
ec2_max_size         = 10
ec2_desired_capacity = 2

# Key Pair (виберіть один з варіантів)
create_key_pair = false
key_name       = "your-existing-key-pair"

# Або створіть новий ключ
# create_key_pair = true
# public_key     = "ssh-rsa AAAAB3NzaC1yc2E... your-email@example.com"
```

### 3. Розгортання

```bash
# Автоматичне розгортання
./scripts/deploy-ec2.sh
```

## 🔧 Детальне налаштування

### EC2 Instance Types

| Тип | vCPU | RAM | Вартість/місяць | Призначення |
|-----|------|-----|-----------------|-------------|
| t3.micro | 2 | 1 GB | ~$7 | Розробка/тестування |
| t3.small | 2 | 2 GB | ~$14 | Малі навантаження |
| t3.medium | 2 | 4 GB | ~$28 | Середні навантаження |
| t3.large | 2 | 8 GB | ~$56 | Великі навантаження |

### Auto Scaling Configuration

```hcl
# Мінімальна кількість інстансів
ec2_min_size = 2

# Максимальна кількість інстансів
ec2_max_size = 10

# Бажана кількість інстансів
ec2_desired_capacity = 2
```

### Scaling Policies

Auto Scaling Group автоматично масштабується на основі:

- **CPU Utilization** > 70% - додає інстанси
- **CPU Utilization** < 30% - видаляє інстанси
- **Health Checks** - замінює нездорові інстанси

## 📋 User Data Script

При запуску нового EC2 інстанса автоматично виконується:

1. **Оновлення системи**
2. **Встановлення Docker та Docker Compose**
3. **Встановлення AWS CLI v2**
4. **Встановлення CloudWatch Agent**
5. **Авторизація в ECR**
6. **Завантаження та запуск додатку**
7. **Налаштування моніторингу**

### Docker Compose на EC2

```yaml
version: '3.8'
services:
  flask-app:
    image: ${ECR_REPOSITORY_URL}:latest
    ports:
      - "5000:5000"
    environment:
      - REDIS_HOST=${REDIS_ENDPOINT}
      - AWS_REGION=${AWS_REGION}
    depends_on:
      - xray-daemon

  xray-daemon:
    image: amazon/aws-xray-daemon:3.3.13
    ports:
      - "2000:2000/udp"
```

## 🔄 CI/CD Pipeline

### Етапи розгортання

1. **Source**: Код завантажується в S3
2. **Build**: CodeBuild збирає Docker образ
3. **Deploy**: Lambda оновлює Launch Template
4. **Scaling**: Auto Scaling Group створює нові інстанси

### Автоматичне оновлення

При новому розгортанні:

1. **CodePipeline** запускається автоматично
2. **Новий Docker образ** збирається та завантажується в ECR
3. **Lambda функція** оновлює Launch Template
4. **Instance Refresh** замінює інстанси поступово
5. **Health Checks** перевіряють нові інстанси

## 🔒 Безпека

### Network Security

- **Private Subnets** - EC2 instances не мають публічних IP
- **Security Groups** - обмежений мережевий доступ
- **NAT Gateway** - вихід в інтернет через NAT

### Access Control

- **IAM Roles** - мінімальні необхідні права
- **SSH доступ** - тільки через bastion host (опціонально)
- **Encrypted storage** - EBS volumes шифруються

### Bastion Host (опціонально)

```hcl
# Увімкніть bastion host
create_bastion         = true
bastion_allowed_cidrs  = ["YOUR_IP/32"]
```

## 📊 Моніторинг

### CloudWatch Metrics

- **CPU Utilization** - використання процесора
- **Memory Utilization** - використання пам'яті
- **Disk I/O** - операції з диском
- **Network I/O** - мережевий трафік

### Logs

- **Application Logs** - `/aws/ec2/flask-app-xray`
- **System Logs** - системні логи EC2
- **Docker Logs** - логи контейнерів

### Health Checks

- **ALB Health Check** - HTTP перевірка `/api/health`
- **Auto Scaling Health** - перевірка стану інстансів
- **Cron Health Check** - локальна перевірка кожні 5 хвилин

## 🛠️ Налагодження

### SSH доступ до інстансів

```bash
# Через bastion host
ssh -i your-key.pem ec2-user@bastion-ip
ssh -i your-key.pem ec2-user@private-instance-ip

# Або через Systems Manager Session Manager
aws ssm start-session --target i-1234567890abcdef0
```

### Перевірка стану додатку

```bash
# На EC2 інстансі
sudo docker-compose ps
sudo docker-compose logs flask-app
sudo docker-compose logs xray-daemon

# Health check
curl http://localhost:5000/api/health
```

### Логи та діагностика

```bash
# CloudWatch логи
aws logs tail /aws/ec2/flask-app-xray --follow

# Auto Scaling Group
aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names flask-app-xray-asg

# EC2 instances
aws ec2 describe-instances --filters "Name=tag:Name,Values=flask-app-xray-*"
```

## 💰 Вартість

### Орієнтовні витрати (eu-central-1)

| Компонент | Вартість/місяць |
|-----------|-----------------|
| EC2 t3.micro (2 instances) | $15 |
| Application Load Balancer | $20 |
| ElastiCache Redis | $15 |
| NAT Gateway | $45 |
| CodePipeline/CodeBuild | $10 |
| **Загалом** | **$105** |

### Оптимізація витрат

- **Spot Instances** - зниження вартості до 90%
- **Reserved Instances** - зниження на 30-50%
- **Auto Scaling** - масштабування за потребою
- **Scheduled Scaling** - зменшення в неробочий час

## 🔧 Кастомізація

### Додавання нових сервісів

1. **Оновіть User Data** скрипт
2. **Додайте в docker-compose.yml**
3. **Налаштуйте Security Groups**
4. **Оновіть Launch Template**

### Масштабування

```bash
# Змініть кількість інстансів
aws autoscaling update-auto-scaling-group \
  --auto-scaling-group-name flask-app-xray-asg \
  --desired-capacity 5

# Або через Terraform
terraform apply -var="ec2_desired_capacity=5"
```

### Оновлення образу

```bash
# Завантажте новий код
./scripts/update-code.sh

# Або вручну запустіть pipeline
aws codepipeline start-pipeline-execution --name flask-app-xray-pipeline
```

## 🚨 Troubleshooting

### Часті проблеми

1. **Інстанси не запускаються**
   - Перевірте User Data скрипт
   - Перевірте Security Groups
   - Перевірте IAM ролі

2. **Додаток не відповідає**
   - Перевірте Health Check endpoint
   - Перевірте Redis підключення
   - Перевірте Docker контейнери

3. **Auto Scaling не працює**
   - Перевірте CloudWatch метрики
   - Перевірте Scaling Policies
   - Перевірте Health Checks

### Корисні команди

```bash
# Перезапуск сервісу на інстансі
sudo systemctl restart flask-app-xray

# Перевірка логів
sudo journalctl -u flask-app-xray -f

# Перевірка Docker
sudo docker system df
sudo docker system prune
```

## 📚 Додаткові ресурси

- [AWS EC2 Documentation](https://docs.aws.amazon.com/ec2/)
- [Auto Scaling Guide](https://docs.aws.amazon.com/autoscaling/)
- [CloudWatch Monitoring](https://docs.aws.amazon.com/cloudwatch/)
- [Docker Compose Reference](https://docs.docker.com/compose/)
