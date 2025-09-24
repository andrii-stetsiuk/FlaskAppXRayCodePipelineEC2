# FlaskAppXRay

Flask додаток з AWS X-Ray інтеграцією та повною CI/CD інфраструктурою на AWS.

## 🚀 Особливості

- **Flask REST API** з Redis для зберігання даних
- **AWS X-Ray трейсинг** для моніторингу та діагностики
- **AWS EC2 Auto Scaling** для контейнеризованого розгортання
- **AWS CodePipeline** для автоматичного CI/CD
- **ElastiCache Redis** для production-ready кешування
- **Application Load Balancer** для високої доступності

## 📡 API Endpoints

### Health Check
```bash
GET /api/health
```
Response:
```json
{
  "service_status": "pass/warning",
  "service_version": "1.0.5"
}
```

### Requests Counter
```bash
GET /api/requests
```
Response:
```json
{
  "container_hostname": "28f26bfaf5df",
  "container_ip": "172.19.0.5",
  "total_count_of_requests": "237"
}
```

## 🏗️ Архітектура

```
┌─────────────────┐    ┌──────────────────┐    ┌─────────────────┐
│   Application   │    │   CodePipeline   │    │   EC2 Auto      │
│   Load Balancer │◄───┤   CI/CD          │◄───┤   Scaling       │
└─────────────────┘    └──────────────────┘    └─────────────────┘
         │                       │                       │
         ▼                       ▼                       ▼
┌─────────────────┐    ┌──────────────────┐    ┌─────────────────┐
│   CloudWatch    │    │      ECR         │    │   ElastiCache   │
│     Logs        │    │   Repository     │    │     Redis       │
└─────────────────┘    └──────────────────┘    └─────────────────┘
                                │
                                ▼
                    ┌──────────────────┐
                    │    AWS X-Ray     │
                    │    Tracing       │
                    └──────────────────┘
```

## 🚀 Швидкий старт

### Локальний запуск

```bash
# Запуск з Docker Compose
docker-compose up --build --scale flask-app=2 --remove-orphans
```

### Розгортання в AWS з CodePipeline

```bash
# Автоматичне розгортання з повною інфраструктурою (EC2)
./scripts/deploy-ec2.sh
```

### Швидке оновлення коду

```bash
# Після внесення змін в код
./scripts/update-code.sh
```

## 📋 Передумови

- **AWS CLI** налаштований з відповідними правами
- **Terraform** версії 1.0+
- **Docker** для локальної розробки
- **Git** для контролю версій

## 🔧 Налаштування

### 1. AWS Credentials
```bash
aws configure
```

### 2. Terraform Variables
```bash
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
# Відредагуйте terraform.tfvars з вашими значеннями
```

### 3. Розгортання інфраструктури
```bash
cd terraform
terraform init
terraform plan
terraform apply
```

## 🔄 CI/CD Pipeline

### Етапи Pipeline

1. **Source**: Отримання коду з S3
2. **Build**: Збірка Docker образу в CodeBuild
3. **Deploy**: Розгортання в EC2 Auto Scaling Group

### Автоматичний запуск

- **S3 Trigger**: Автоматично при завантаженні нового коду
- **GitHub Webhook**: При push в репозиторій (опціонально)

### Моніторинг

- **CodePipeline Console**: Статус виконання
- **CloudWatch Logs**: Детальні логи
- **X-Ray Console**: Трейси та метрики

## 🏷️ Тегування Docker образів

Образі автоматично тегуються з:
- `latest` - остання успішна збірка
- `{commit-hash}` - конкретний коміт

## 📊 Моніторинг та Логування

### AWS X-Ray
- Автоматичний трейсинг всіх HTTP запитів
- Детальна інформація про виконання
- Фільтрація по сервісу `FlaskApp`

### CloudWatch
- **EC2 Logs**: `/aws/ec2/flask-app-xray`
- **CodeBuild Logs**: `/aws/codebuild/flask-app-xray-build`
- **Lambda Logs**: `/aws/lambda/flask-app-xray-codepipeline-trigger`

### Health Checks
- **ALB Health Check**: `/api/health`
- **EC2 Health Check**: Docker HEALTHCHECK + cron job

## 🔒 Безпека

- **Non-root контейнер**: Безпечний користувач в Docker
- **Private Subnets**: EC2 instances в приватних мережах
- **IAM Roles**: Мінімальні необхідні права
- **Encrypted Storage**: S3 та ECR шифрування
- **VPC Security Groups**: Обмежений мережевий доступ

## 💰 Вартість

Орієнтовна вартість на місяць (eu-central-1):

| Сервіс | Вартість |
|--------|----------|
| EC2 t3.micro (2 instances) | ~$15 |
| Application Load Balancer | ~$20 |
| ElastiCache Redis | ~$15 |
| NAT Gateway | ~$45 |
| CodePipeline/CodeBuild | ~$10 |
| **Загалом** | **~$105** |

## 🛠️ Розробка

### Локальна розробка
```bash
# Встановлення залежностей
pip install -r requirements.txt

# Запуск додатку
python app.py
```

### Тестування
```bash
# Health check
curl http://localhost:5000/api/health

# Requests endpoint
curl http://localhost:5000/api/requests
```

### Оновлення коду
1. Внесіть зміни в код
2. Запустіть `./scripts/update-code.sh`
3. Pipeline автоматично збере та розгорне зміни

## 📚 Документація

- [CodePipeline Integration](CODEPIPELINE.md) - Детальна інформація про CI/CD
- [Terraform Infrastructure](terraform/README.md) - Інфраструктурна документація

## 🧹 Очищення

```bash
# Видалення всієї інфраструктури
cd terraform
terraform destroy
```

## 🤝 Внесок

1. Fork репозиторій
2. Створіть feature branch
3. Commit зміни
4. Push в branch
5. Створіть Pull Request

## 📄 Ліцензія

MIT License - дивіться [LICENSE](LICENSE) файл для деталей.
