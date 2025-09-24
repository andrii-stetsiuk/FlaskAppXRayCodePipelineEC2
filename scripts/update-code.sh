#!/bin/bash

# Quick code update script for FlaskAppXRay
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

echo -e "${GREEN}🚀 Updating FlaskAppXRay code...${NC}"

# Check if terraform.tfvars exists and get source bucket
if [ ! -f "terraform/terraform.tfvars" ]; then
    echo -e "${RED}❌ terraform.tfvars not found. Please run deploy-with-pipeline.sh first.${NC}"
    exit 1
fi

SOURCE_BUCKET=$(grep "source_bucket_name" terraform/terraform.tfvars | cut -d'"' -f2)

if [ -z "$SOURCE_BUCKET" ]; then
    echo -e "${RED}❌ source_bucket_name not found in terraform.tfvars${NC}"
    exit 1
fi

echo -e "${BLUE}📦 Source bucket: ${SOURCE_BUCKET}${NC}"

# Create source code zip
echo -e "${YELLOW}📦 Creating source code zip...${NC}"
zip -r source.zip . -x "*.git*" "*terraform*" "*scripts*" "*.DS_Store*" "*.zip" "*.md"

# Upload source code to S3
echo -e "${YELLOW}📤 Uploading source code to S3...${NC}"
aws s3 cp source.zip s3://${SOURCE_BUCKET}/source.zip

echo -e "${GREEN}✅ Source code uploaded successfully${NC}"

# Check pipeline status
echo -e "${YELLOW}🔍 Checking pipeline status...${NC}"
PIPELINE_NAME="${PROJECT_NAME}-pipeline"

# Get latest pipeline execution
LATEST_EXECUTION=$(aws codepipeline list-pipeline-executions \
    --pipeline-name ${PIPELINE_NAME} \
    --max-items 1 \
    --query 'pipelineExecutionSummaries[0].pipelineExecutionId' \
    --output text)

if [ "$LATEST_EXECUTION" != "None" ] && [ "$LATEST_EXECUTION" != "" ]; then
    echo -e "${BLUE}📊 Latest execution: ${LATEST_EXECUTION}${NC}"

    # Get execution status
    STATUS=$(aws codepipeline get-pipeline-execution \
        --pipeline-name ${PIPELINE_NAME} \
        --pipeline-execution-id ${LATEST_EXECUTION} \
        --query 'pipelineExecution.status' \
        --output text)

    echo -e "${BLUE}📈 Execution status: ${STATUS}${NC}"
fi

# Trigger pipeline if S3 trigger is not enabled
echo -e "${YELLOW}🔄 Checking if manual trigger is needed...${NC}"

# Check if Lambda trigger exists
LAMBDA_EXISTS=$(aws lambda list-functions \
    --query "Functions[?FunctionName=='${PROJECT_NAME}-codepipeline-trigger'].FunctionName" \
    --output text)

if [ -z "$LAMBDA_EXISTS" ]; then
    echo -e "${YELLOW}⚡ Triggering pipeline manually...${NC}"
    aws codepipeline start-pipeline-execution --name ${PIPELINE_NAME}
    echo -e "${GREEN}✅ Pipeline triggered successfully${NC}"
else
    echo -e "${GREEN}✅ Lambda trigger detected - pipeline will start automatically${NC}"
fi

# Clean up
rm -f source.zip

echo -e "${GREEN}🎉 Code update completed!${NC}"
echo -e "${BLUE}📝 You can monitor the pipeline execution in the AWS CodePipeline console${NC}"
echo -e "${BLUE}🔗 Pipeline URL: https://${AWS_REGION}.console.aws.amazon.com/codesuite/codepipeline/pipelines/${PIPELINE_NAME}/view${NC}"

# Optional: Wait and check deployment status
read -p "Do you want to wait for deployment completion? (y/n): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    echo -e "${YELLOW}⏳ Waiting for deployment to complete...${NC}"

    while true; do
        STATUS=$(aws codepipeline get-pipeline-state \
            --name ${PIPELINE_NAME} \
            --query 'stageStates[?stageName==`Deploy`].latestExecution.status' \
            --output text)

        if [ "$STATUS" = "Succeeded" ]; then
            echo -e "${GREEN}✅ Deployment completed successfully!${NC}"
            break
        elif [ "$STATUS" = "Failed" ]; then
            echo -e "${RED}❌ Deployment failed!${NC}"
            echo -e "${YELLOW}Check the CodePipeline console for details${NC}"
            break
        else
            echo -e "${YELLOW}⏳ Deployment status: ${STATUS}${NC}"
            sleep 30
        fi
    done
fi
