#!/bin/bash

# FlaskAppXRay EC2 Deployment Script
set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
AWS_REGION="eu-central-1"
PROJECT_NAME="flask-app-xray"
TERRAFORM_DIR="terraform"
SOURCE_BUCKET_NAME="${PROJECT_NAME}-source-$(date +%s)"

echo -e "${GREEN}🚀 Starting FlaskAppXRay EC2 deployment...${NC}"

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
    echo -e "${YELLOW}💡 Don't forget to set your EC2 key pair configuration!${NC}"
    exit 1
fi

# Create source S3 bucket for CodePipeline
echo -e "${YELLOW}📦 Creating source S3 bucket...${NC}"
aws s3 mb s3://${SOURCE_BUCKET_NAME} --region ${AWS_REGION}
echo -e "${GREEN}✅ Source bucket created: ${SOURCE_BUCKET_NAME}${NC}"

# Update terraform.tfvars with source bucket
echo -e "${YELLOW}📝 Updating terraform.tfvars with source bucket...${NC}"
if grep -q "source_bucket_name" ${TERRAFORM_DIR}/terraform.tfvars; then
    sed -i.bak "s/source_bucket_name = \".*\"/source_bucket_name = \"${SOURCE_BUCKET_NAME}\"/" ${TERRAFORM_DIR}/terraform.tfvars
else
    echo "source_bucket_name = \"${SOURCE_BUCKET_NAME}\"" >> ${TERRAFORM_DIR}/terraform.tfvars
fi

# Create source code zip
echo -e "${YELLOW}📦 Creating source code zip...${NC}"
zip -r source.zip . -x "*.git*" "*terraform*" "*scripts*" "*.DS_Store*" "*.zip"

# Upload source code to S3
echo -e "${YELLOW}📤 Uploading source code to S3...${NC}"
aws s3 cp source.zip s3://${SOURCE_BUCKET_NAME}/source.zip
echo -e "${GREEN}✅ Source code uploaded${NC}"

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
PIPELINE_NAME=$(terraform output -raw codepipeline_name)
ECR_REPOSITORY_URL=$(terraform output -raw ecr_repository_url)
AUTOSCALING_GROUP=$(terraform output -raw autoscaling_group_name)

echo -e "${GREEN}🎉 Deployment Summary:${NC}"
echo -e "${GREEN}Application URL: ${APPLICATION_URL}${NC}"
echo -e "${GREEN}Health Check: ${HEALTH_URL}${NC}"
echo -e "${GREEN}Requests Endpoint: ${REQUESTS_URL}${NC}"
echo -e "${BLUE}CodePipeline: ${PIPELINE_NAME}${NC}"
echo -e "${BLUE}ECR Repository: ${ECR_REPOSITORY_URL}${NC}"
echo -e "${BLUE}Source Bucket: ${SOURCE_BUCKET_NAME}${NC}"
echo -e "${BLUE}Auto Scaling Group: ${AUTOSCALING_GROUP}${NC}"

# Trigger initial pipeline execution
echo -e "${YELLOW}🔄 Triggering initial pipeline execution...${NC}"
aws codepipeline start-pipeline-execution --name ${PIPELINE_NAME}

echo -e "${GREEN}🎯 Deployment completed! Your Flask app is now running on EC2 with Auto Scaling.${NC}"
echo -e "${YELLOW}💡 You can view the pipeline execution in the AWS CodePipeline console.${NC}"
echo -e "${YELLOW}💡 You can view X-Ray traces in the AWS X-Ray console.${NC}"
echo -e "${YELLOW}💡 You can monitor EC2 instances in the Auto Scaling Group console.${NC}"

echo -e "${BLUE}📝 Next steps:${NC}"
echo -e "${BLUE}1. Make changes to your code${NC}"
echo -e "${BLUE}2. Create a new zip file: zip -r source.zip . -x \"*.git*\" \"*terraform*\" \"*scripts*\" \"*.DS_Store*\" \"*.zip\"${NC}"
echo -e "${BLUE}3. Upload to S3: aws s3 cp source.zip s3://${SOURCE_BUCKET_NAME}/source.zip${NC}"
echo -e "${BLUE}4. The pipeline will automatically trigger and deploy your changes${NC}"
echo -e "${BLUE}5. New EC2 instances will be created with the updated application${NC}"

# Clean up local files
cd ..
rm -f source.zip

echo -e "${YELLOW}⏳ Waiting for EC2 instances to be ready...${NC}"
echo -e "${YELLOW}This may take 5-10 minutes for the first deployment.${NC}"

# Optional: Wait and check deployment status
read -p "Do you want to wait for deployment completion? (y/n): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    echo -e "${YELLOW}⏳ Waiting for deployment to complete...${NC}"

    while true; do
        # Check if instances are healthy in the target group
        HEALTHY_INSTANCES=$(aws elbv2 describe-target-health \
            --target-group-arn $(terraform -chdir=${TERRAFORM_DIR} output -raw target_group_arn 2>/dev/null || echo "") \
            --query 'TargetHealthDescriptions[?TargetHealth.State==`healthy`].Target.Id' \
            --output text 2>/dev/null || echo "")

        if [ ! -z "$HEALTHY_INSTANCES" ]; then
            echo -e "${GREEN}✅ Deployment completed successfully!${NC}"
            echo -e "${GREEN}Healthy instances: $(echo $HEALTHY_INSTANCES | wc -w)${NC}"
            break
        else
            echo -e "${YELLOW}⏳ Waiting for healthy instances...${NC}"
            sleep 30
        fi
    done
fi
