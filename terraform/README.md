# FlaskAppXRay Terraform Infrastructure

Цей Terraform код створює повну AWS інфраструктуру для Flask додатку з AWS X-Ray інтеграцією.

## Архітектура

Інфраструктура включає:

- **VPC** з публічними та приватними підмережами в двох AZ
- **Application Load Balancer** для розподілу навантаження
- **ECS Fargate** кластер для запуску контейнерів
- **ElastiCache Redis** для зберігання даних
- **AWS X-Ray** для трейсингу та моніторингу
- **CloudWatch Logs** для логування
- **IAM ролі та політики** для безпеки

## Передумови

1. **AWS CLI** налаштований з відповідними правами
2. **Terraform** версії 1.0 або новішої
3. **Docker** для збірки образу
4. **AWS ECR** репозиторій для зберігання образу

## Налаштування

### 1. Налаштування змінних

```bash
cp terraform.tfvars.example terraform.tfvars
```

Відредагуйте `terraform.tfvars` та вкажіть ваші значення:

```hcl
aws_region     = "eu-central-1"
aws_account_id = "123456789012"  # Ваш AWS Account ID
redis_auth_token = "your-secure-token"
```

### 2. Створення ECR репозиторію

```bash
aws ecr create-repository --repository-name flask-app-xray --region eu-central-1
```

### 3. Збірка та завантаження Docker образу

```bash
# Отримайте AWS Account ID
aws sts get-caller-identity --query Account --output text

# Встановіть змінну (замініть YOUR_ACCOUNT_ID)
export AWS_ACCOUNT_ID=YOUR_ACCOUNT_ID

# Авторизуйтеся в ECR
aws ecr get-login-password --region eu-central-1 | docker login --username AWS --password-stdin $AWS_ACCOUNT_ID.dkr.ecr.eu-central-1.amazonaws.com

# Зберіть образ
docker build -t flask-app-xray .

# Тегуйте образ
docker tag flask-app-xray:latest $AWS_ACCOUNT_ID.dkr.ecr.eu-central-1.amazonaws.com/flask-app-xray:latest

# Завантажте в ECR
docker push $AWS_ACCOUNT_ID.dkr.ecr.eu-central-1.amazonaws.com/flask-app-xray:latest
```

### 4. Розгортання інфраструктури

```bash
cd terraform

# Ініціалізація Terraform
terraform init

# Планування змін
terraform plan

# Застосування змін
terraform apply
```

## Використання

Після успішного розгортання ви отримаєте:

- **Application URL**: `http://<alb-dns-name>`
- **Health Check**: `http://<alb-dns-name>/api/health`
- **Requests Endpoint**: `http://<alb-dns-name>/api/requests`

## AWS X-Ray

- X-Ray daemon запускається як sidecar контейнер
- Трейси доступні в AWS X-Ray консолі
- Фільтруйте по сервісу `FlaskApp`

## Моніторинг

- **CloudWatch Logs**: `/aws/ecs/flask-app-xray`
- **ECS Service**: моніторинг через AWS консоль
- **Load Balancer**: метрики та health checks

## Безпека

- Контейнери запускаються в приватних підмережах
- Redis доступний тільки з ECS tasks
- X-Ray daemon має мінімальні необхідні права
- Використовується non-root користувач в контейнері

## Масштабування

Для зміни кількості інстансів:

```bash
# Змініть змінну в terraform.tfvars
flask_app_desired_count = 4

# Застосуйте зміни
terraform apply
```

## Очищення

Для видалення всієї інфраструктури:

```bash
terraform destroy
```

## Структура файлів

```text
terraform/
├── main.tf                 # Основна конфігурація VPC та мережі
├── ec2.tf                  # EC2 Auto Scaling Group, Launch Template
├── load-balancer.tf        # Application Load Balancer
├── redis.tf                # ElastiCache Redis
├── codebuild.tf            # CodeBuild проект та ECR
├── codepipeline.tf         # CodePipeline
├── codepipeline-iam.tf     # IAM ролі для CodePipeline
├── webhook.tf              # Webhooks та Lambda функції
├── s3.tf                   # S3 buckets для артефактів
├── security-groups.tf      # Security Groups
├── variables.tf            # Змінні
├── outputs.tf              # Вихідні значення
├── versions.tf             # Версії провайдерів
├── user_data.sh            # User Data скрипт для EC2
├── lambda_function.py      # Lambda функція для тригера
├── lambda_deploy.py        # Lambda функція для розгортання
├── terraform.tfvars.example # Приклад конфігурації
└── README.md               # Документація
```

## Вартість

Орієнтовна вартість на місяць (eu-central-1):
- EC2 t3.micro (2 instances): ~$15
- Application Load Balancer: ~$20
- ElastiCache Redis (cache.t3.micro): ~$15
- NAT Gateway: ~$45
- CodePipeline/CodeBuild: ~$10

**Загальна вартість: ~$105/місяць**
