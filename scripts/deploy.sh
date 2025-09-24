#!/bin/bash

# FlaskAppXRay Deployment Script
set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
AWS_REGION="eu-central-1"
PROJECT_NAME="flask-app-xray"
TERRAFORM_DIR="terraform"

echo -e "${GREEN}🚀 Starting FlaskAppXRay deployment...${NC}"

# Check prerequisites
echo -e "${YELLOW}📋 Checking prerequisites...${NC}"

if ! command -v aws &> /dev/null; then
    echo -e "${RED}❌ AWS CLI not found. Please install AWS CLI.${NC}"
    exit 1
fi

if ! command -v terraform &> /dev/null; then
    echo -e "${RED}❌ Terraform not found. Please install Terraform.${NC}"
    exit 1
fi

if ! command -v docker &> /dev/null; then
    echo -e "${RED}❌ Docker not found. Please install Docker.${NC}"
    exit 1
fi

# Get AWS Account ID
echo -e "${YELLOW}🔍 Getting AWS Account ID...${NC}"
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
echo -e "${GREEN}✅ AWS Account ID: ${AWS_ACCOUNT_ID}${NC}"

# Check if terraform.tfvars exists
if [ ! -f "${TERRAFORM_DIR}/terraform.tfvars" ]; then
    echo -e "${RED}❌ terraform.tfvars not found. Please copy terraform.tfvars.example and configure it.${NC}"
    exit 1
fi

# Create ECR repository if it doesn't exist
echo -e "${YELLOW}📦 Checking ECR repository...${NC}"
if ! aws ecr describe-repositories --repository-names ${PROJECT_NAME} --region ${AWS_REGION} &> /dev/null; then
    echo -e "${YELLOW}📦 Creating ECR repository...${NC}"
    aws ecr create-repository --repository-name ${PROJECT_NAME} --region ${AWS_REGION}
    echo -e "${GREEN}✅ ECR repository created${NC}"
else
    echo -e "${GREEN}✅ ECR repository already exists${NC}"
fi

# Build and push Docker image
echo -e "${YELLOW}🐳 Building Docker image...${NC}"
docker build -t ${PROJECT_NAME} .

echo -e "${YELLOW}🔐 Logging in to ECR...${NC}"
aws ecr get-login-password --region ${AWS_REGION} | docker login --username AWS --password-stdin ${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com

echo -e "${YELLOW}🏷️  Tagging Docker image...${NC}"
docker tag ${PROJECT_NAME}:latest ${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/${PROJECT_NAME}:latest

echo -e "${YELLOW}📤 Pushing Docker image to ECR...${NC}"
docker push ${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/${PROJECT_NAME}:latest

echo -e "${GREEN}✅ Docker image pushed successfully${NC}"

# Deploy infrastructure with Terraform
echo -e "${YELLOW}🏗️  Deploying infrastructure with Terraform...${NC}"
cd ${TERRAFORM_DIR}

echo -e "${YELLOW}🔧 Initializing Terraform...${NC}"
terraform init

echo -e "${YELLOW}📋 Planning Terraform changes...${NC}"
terraform plan

echo -e "${YELLOW}🚀 Applying Terraform changes...${NC}"
terraform apply -auto-approve

# Get outputs
echo -e "${GREEN}✅ Deployment completed successfully!${NC}"
echo -e "${GREEN}📊 Getting deployment information...${NC}"

APPLICATION_URL=$(terraform output -raw application_url)
HEALTH_URL=$(terraform output -raw health_check_url)
REQUESTS_URL=$(terraform output -raw requests_url)

echo -e "${GREEN}🎉 Deployment Summary:${NC}"
echo -e "${GREEN}Application URL: ${APPLICATION_URL}${NC}"
echo -e "${GREEN}Health Check: ${HEALTH_URL}${NC}"
echo -e "${GREEN}Requests Endpoint: ${REQUESTS_URL}${NC}"

echo -e "${YELLOW}🔍 Testing health endpoint...${NC}"
sleep 30  # Wait for services to start

if curl -f -s ${HEALTH_URL} > /dev/null; then
    echo -e "${GREEN}✅ Health check passed${NC}"
else
    echo -e "${YELLOW}⚠️  Health check failed - services may still be starting${NC}"
fi

echo -e "${GREEN}🎯 Deployment completed! Your Flask app is now running on AWS.${NC}"
echo -e "${YELLOW}💡 You can view X-Ray traces in the AWS X-Ray console.${NC}"
