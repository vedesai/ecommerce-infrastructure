#!/bin/bash
# AI Generated Code by Deloitte + Cursor (BEGIN)
# Crest & Thread E-commerce - Deployment Script
# Usage: ./scripts/deploy.sh [environment] [component]
# Example: ./scripts/deploy.sh dev all

set -e

# Configuration
AWS_PROFILE="${AWS_PROFILE:-vedesai-mcp-iac}"
AWS_REGION="${AWS_REGION:-us-east-1}"
PROJECT_NAME="crest-thread"
ENVIRONMENT="${1:-dev}"
COMPONENT="${2:-all}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}================================================${NC}"
echo -e "${BLUE}  Crest & Thread E-commerce Deployment${NC}"
echo -e "${BLUE}================================================${NC}"
echo -e "Environment: ${GREEN}${ENVIRONMENT}${NC}"
echo -e "Component: ${GREEN}${COMPONENT}${NC}"
echo -e "AWS Profile: ${GREEN}${AWS_PROFILE}${NC}"
echo -e "AWS Region: ${GREEN}${AWS_REGION}${NC}"
echo ""

# Verify AWS credentials
echo -e "${YELLOW}Verifying AWS credentials...${NC}"
aws sts get-caller-identity --profile ${AWS_PROFILE} --region ${AWS_REGION}

# Function to deploy a CloudFormation stack
deploy_stack() {
    local stack_name=$1
    local template_file=$2
    local parameters=$3
    
    echo -e "\n${YELLOW}Deploying ${stack_name}...${NC}"
    
    aws cloudformation deploy \
        --template-file ${template_file} \
        --stack-name ${stack_name} \
        --parameter-overrides Environment=${ENVIRONMENT} ProjectName=${PROJECT_NAME} ${parameters} \
        --capabilities CAPABILITY_NAMED_IAM \
        --profile ${AWS_PROFILE} \
        --region ${AWS_REGION} \
        --no-fail-on-empty-changeset
    
    echo -e "${GREEN}✓ ${stack_name} deployed successfully${NC}"
}

# Deploy Network Stack
deploy_network() {
    deploy_stack \
        "${PROJECT_NAME}-${ENVIRONMENT}-network" \
        "cloudformation/network-stack.yaml"
}

# Deploy Frontend Stack
deploy_frontend() {
    deploy_stack \
        "${PROJECT_NAME}-${ENVIRONMENT}-frontend" \
        "cloudformation/frontend-stack.yaml"
    
    # Build and deploy frontend assets
    echo -e "\n${YELLOW}Building frontend...${NC}"
    cd frontend
    npm ci
    npm run build
    
    # Get bucket name
    BUCKET_NAME="${PROJECT_NAME}-${ENVIRONMENT}-frontend-$(aws sts get-caller-identity --profile ${AWS_PROFILE} --query Account --output text)"
    
    echo -e "${YELLOW}Uploading to S3...${NC}"
    aws s3 sync dist/ s3://${BUCKET_NAME}/ \
        --delete \
        --profile ${AWS_PROFILE} \
        --region ${AWS_REGION}
    
    # Invalidate CloudFront
    DISTRIBUTION_ID=$(aws cloudformation describe-stacks \
        --stack-name ${PROJECT_NAME}-${ENVIRONMENT}-frontend \
        --profile ${AWS_PROFILE} \
        --region ${AWS_REGION} \
        --query "Stacks[0].Outputs[?OutputKey=='CloudFrontDistributionId'].OutputValue" \
        --output text)
    
    if [ -n "$DISTRIBUTION_ID" ] && [ "$DISTRIBUTION_ID" != "None" ]; then
        echo -e "${YELLOW}Invalidating CloudFront cache...${NC}"
        aws cloudfront create-invalidation \
            --distribution-id ${DISTRIBUTION_ID} \
            --paths "/*" \
            --profile ${AWS_PROFILE}
    fi
    
    cd ..
    echo -e "${GREEN}✓ Frontend deployed successfully${NC}"
}

# Deploy Backend Stack
deploy_backend() {
    deploy_stack \
        "${PROJECT_NAME}-${ENVIRONMENT}-backend" \
        "cloudformation/backend-stack.yaml"
    
    # Build Docker image
    echo -e "\n${YELLOW}Building Docker image...${NC}"
    cd backend
    ./mvnw clean package -DskipTests -B
    
    # Get ECR repository URI
    ECR_URI=$(aws cloudformation describe-stacks \
        --stack-name ${PROJECT_NAME}-${ENVIRONMENT}-backend \
        --profile ${AWS_PROFILE} \
        --region ${AWS_REGION} \
        --query "Stacks[0].Outputs[?OutputKey=='ECRRepositoryUri'].OutputValue" \
        --output text)
    
    # Login to ECR
    echo -e "${YELLOW}Logging into ECR...${NC}"
    aws ecr get-login-password --profile ${AWS_PROFILE} --region ${AWS_REGION} | \
        docker login --username AWS --password-stdin ${ECR_URI%/*}
    
    # Build and push Docker image
    echo -e "${YELLOW}Building and pushing Docker image...${NC}"
    docker build -t ${ECR_URI}:latest .
    docker push ${ECR_URI}:latest
    
    # Update ECS service
    echo -e "${YELLOW}Updating ECS service...${NC}"
    aws ecs update-service \
        --cluster ${PROJECT_NAME}-${ENVIRONMENT}-cluster \
        --service ${PROJECT_NAME}-${ENVIRONMENT}-backend-service \
        --force-new-deployment \
        --profile ${AWS_PROFILE} \
        --region ${AWS_REGION}
    
    cd ..
    echo -e "${GREEN}✓ Backend deployed successfully${NC}"
}

# Print deployment URLs
print_urls() {
    echo -e "\n${BLUE}================================================${NC}"
    echo -e "${BLUE}  Deployment URLs${NC}"
    echo -e "${BLUE}================================================${NC}"
    
    FRONTEND_URL=$(aws cloudformation describe-stacks \
        --stack-name ${PROJECT_NAME}-${ENVIRONMENT}-frontend \
        --profile ${AWS_PROFILE} \
        --region ${AWS_REGION} \
        --query "Stacks[0].Outputs[?OutputKey=='FrontendUrl'].OutputValue" \
        --output text 2>/dev/null || echo "Not deployed")
    
    BACKEND_URL=$(aws cloudformation describe-stacks \
        --stack-name ${PROJECT_NAME}-${ENVIRONMENT}-backend \
        --profile ${AWS_PROFILE} \
        --region ${AWS_REGION} \
        --query "Stacks[0].Outputs[?OutputKey=='BackendUrl'].OutputValue" \
        --output text 2>/dev/null || echo "Not deployed")
    
    echo -e "Frontend: ${GREEN}${FRONTEND_URL}${NC}"
    echo -e "Backend:  ${GREEN}${BACKEND_URL}${NC}"
}

# Main deployment logic
case ${COMPONENT} in
    "network")
        deploy_network
        ;;
    "frontend")
        deploy_frontend
        ;;
    "backend")
        deploy_backend
        ;;
    "all")
        deploy_network
        deploy_frontend
        deploy_backend
        ;;
    *)
        echo -e "${RED}Unknown component: ${COMPONENT}${NC}"
        echo "Usage: ./scripts/deploy.sh [environment] [component]"
        echo "Components: network, frontend, backend, all"
        exit 1
        ;;
esac

print_urls

echo -e "\n${GREEN}================================================${NC}"
echo -e "${GREEN}  Deployment Complete!${NC}"
echo -e "${GREEN}================================================${NC}"
# AI Generated Code by Deloitte + Cursor (END)