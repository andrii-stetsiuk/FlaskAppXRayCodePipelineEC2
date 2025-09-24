# AWS CodePipeline Integration для FlaskAppXRay

Цей проект інтегрований з AWS CodePipeline для автоматичного CI/CD розгортання.

## Архітектура CodePipeline

Pipeline включає наступні етапи:

1. **Source** - Отримання коду з S3 bucket
2. **Build** - Збірка Docker образу та завантаження в ECR
3. **Deploy** - Розгортання в ECS Fargate

## Компоненти

### CodePipeline
- **Pipeline Name**: `flask-app-xray-pipeline`
- **Source**: S3 bucket з zip файлом коду
- **Build**: CodeBuild проект для збірки
- **Deploy**: ECS service оновлення

### CodeBuild
- **Project Name**: `flask-app-xray-build`
- **Compute Type**: `BUILD_GENERAL1_SMALL`
- **Image**: `aws/codebuild/amazonlinux2-x86_64-standard:5.0`
- **Buildspec**: `buildspec.yml`

### ECR Repository
- **Repository Name**: `flask-app-xray`
- **Image Tagging**: Автоматичне тегування з commit hash
- **Lifecycle Policy**: Зберігання останніх 10 образів

### S3 Buckets
- **Artifacts Bucket**: Для зберігання артефактів pipeline
- **Source Bucket**: Для зберігання zip файлів з кодом

## Налаштування

### 1. Початкове розгортання

```bash
# Використовуйте скрипт для повного розгортання
./scripts/deploy-with-pipeline.sh
```

### 2. Ручне налаштування

#### Створення terraform.tfvars
```bash
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
```

Відредагуйте файл:
```hcl
aws_region     = "eu-central-1"
aws_account_id = "123456789012"
source_bucket_name = "your-source-bucket-name"
redis_auth_token = "your-secure-token"
```

#### Розгортання інфраструктури
```bash
cd terraform
terraform init
terraform plan
terraform apply
```

## Використання Pipeline

### Автоматичний запуск через S3

1. **Створіть zip файл з кодом**:
```bash
zip -r source.zip . -x "*.git*" "*terraform*" "*scripts*" "*.DS_Store*" "*.zip"
```

2. **Завантажте в S3**:
```bash
aws s3 cp source.zip s3://your-source-bucket/source.zip
```

3. **Pipeline автоматично запуститься** через Lambda тригер

### Ручний запуск

```bash
# Запустити pipeline вручну
aws codepipeline start-pipeline-execution --name flask-app-xray-pipeline
```

### GitHub Webhook (опціонально)

Для автоматичного запуску при push в GitHub:

1. **Увімкніть GitHub webhook** в `terraform.tfvars`:
```hcl
enable_github_webhook = true
github_webhook_secret = "your-github-webhook-secret"
```

2. **Отримайте webhook URL**:
```bash
terraform output github_webhook_url
```

3. **Додайте webhook в GitHub**:
   - URL: отриманий з terraform output
   - Secret: значення з `github_webhook_secret`
   - Events: Push events

## Моніторинг

### CodePipeline Console
- Переглядайте статус виконання pipeline
- Переглядайте логи кожного етапу
- Деталі помилок та попереджень

### CloudWatch Logs
- **CodeBuild Logs**: `/aws/codebuild/flask-app-xray-build`
- **ECS Logs**: `/aws/ecs/flask-app-xray`
- **Lambda Logs**: `/aws/lambda/flask-app-xray-codepipeline-trigger`

### X-Ray Tracing
- Трейси доступні в AWS X-Ray консолі
- Фільтруйте по сервісу `FlaskApp`

## Buildspec.yml

Файл `buildspec.yml` налаштований для:

1. **Авторизації в ECR**
2. **Збірки Docker образу**
3. **Тегування з commit hash**
4. **Завантаження в ECR**
5. **Створення imagedefinitions.json**

### Кастомізація Buildspec

Додайте тести або додаткові кроки:

```yaml
version: 0.2

phases:
  install:
    runtime-versions:
      python: 3.10
    commands:
      - echo Installing dependencies...
      - pip install -r requirements.txt

  pre_build:
    commands:
      - echo Running tests...
      - python -m pytest tests/

  build:
    commands:
      - echo Building Docker image...
      # ... existing build commands

  post_build:
    commands:
      - echo Build completed successfully!
      # ... existing post_build commands
```

## Безпека

### IAM Ролі
- **CodePipeline Role**: Доступ до S3, CodeBuild, ECS
- **CodeBuild Role**: Доступ до ECR, S3, CloudWatch Logs
- **Lambda Role**: Тригер pipeline

### Шифрування
- **S3 Artifacts**: Шифрування з KMS
- **ECR Images**: Автоматичне шифрування
- **Lambda Environment**: Захищені змінні

### Секрети
- **Redis Auth Token**: Зберігається в terraform.tfvars
- **GitHub Webhook Secret**: Захищений параметр

## Troubleshooting

### Часті проблеми

1. **Pipeline не запускається**:
   - Перевірте IAM права
   - Перевірте S3 bucket permissions
   - Перевірте Lambda тригер

2. **Build fails**:
   - Перевірте Dockerfile
   - Перевірте ECR permissions
   - Перевірте buildspec.yml

3. **Deploy fails**:
   - Перевірте ECS service
   - Перевірте task definition
   - Перевірте health checks

### Логи та діагностика

```bash
# Переглянути логи CodeBuild
aws logs tail /aws/codebuild/flask-app-xray-build --follow

# Переглянути статус pipeline
aws codepipeline get-pipeline-state --name flask-app-xray-pipeline

# Переглянути останні виконання
aws codepipeline list-pipeline-executions --pipeline-name flask-app-xray-pipeline
```

## Вартість

Орієнтовна вартість на місяць:
- **CodePipeline**: ~$1 за активний pipeline
- **CodeBuild**: ~$0.005 за хвилину збірки
- **ECR**: ~$0.10 за GB на місяць
- **S3**: ~$0.023 за GB на місяць
- **Lambda**: ~$0.20 за 1M запитів

**Загальна вартість CI/CD**: ~$10-20/місяць (залежно від частоти збірок)

## Очищення

Для видалення всієї інфраструктури:

```bash
cd terraform
terraform destroy
```

**Увага**: Це видалить всі ресурси, включаючи ECR образи та S3 артефакти.
