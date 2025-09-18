#!/bin/bash

# Spring PetClinic AWS Deployment Script
# This script deploys the infrastructure and application to AWS

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
AWS_REGION=${AWS_REGION:-us-east-1}
ENVIRONMENT=${ENVIRONMENT:-dev}
TF_DIR="terraform"
K8S_DIR="kubernetes"

echo -e "${GREEN}🚀 Starting Spring PetClinic AWS Deployment${NC}"
echo "Environment: $ENVIRONMENT"
echo "AWS Region: $AWS_REGION"
echo ""

# Function to check prerequisites
check_prerequisites() {
    echo -e "${YELLOW}📋 Checking prerequisites...${NC}"
    
    # Check if AWS CLI is installed
    if ! command -v aws &> /dev/null; then
        echo -e "${RED}❌ AWS CLI is not installed${NC}"
        exit 1
    fi
    
    # Check if Terraform is installed
    if ! command -v terraform &> /dev/null; then
        echo -e "${RED}❌ Terraform is not installed${NC}"
        exit 1
    fi
    
    # Check if kubectl is installed
    if ! command -v kubectl &> /dev/null; then
        echo -e "${RED}❌ kubectl is not installed${NC}"
        exit 1
    fi
    
    # Check AWS credentials
    if ! aws sts get-caller-identity &> /dev/null; then
        echo -e "${RED}❌ AWS credentials not configured${NC}"
        exit 1
    fi
    
    echo -e "${GREEN}✅ All prerequisites met${NC}"
}

# Function to deploy infrastructure
deploy_infrastructure() {
    echo -e "${YELLOW}🏗️  Deploying infrastructure...${NC}"
    
    cd $TF_DIR
    
    # Initialize Terraform
    echo "Initializing Terraform..."
    terraform init
    
    # Plan deployment
    echo "Planning deployment..."
    terraform plan -var="aws_region=$AWS_REGION" -var="environment=$ENVIRONMENT"
    
    # Apply deployment
    echo "Applying deployment..."
    terraform apply -auto-approve -var="aws_region=$AWS_REGION" -var="environment=$ENVIRONMENT"
    
    # Get outputs
    echo "Getting Terraform outputs..."
    EKS_CLUSTER_NAME=$(terraform output -raw eks_cluster_id | cut -d'/' -f2)
    RDS_ENDPOINT=$(terraform output -raw rds_endpoint)
    ALB_DNS=$(terraform output -raw alb_dns_name)
    
    echo -e "${GREEN}✅ Infrastructure deployed successfully${NC}"
    echo "EKS Cluster: $EKS_CLUSTER_NAME"
    echo "RDS Endpoint: $RDS_ENDPOINT"
    echo "ALB DNS: $ALB_DNS"
    
    cd ..
}

# Function to configure kubectl
configure_kubectl() {
    echo -e "${YELLOW}🔧 Configuring kubectl...${NC}"
    
    aws eks update-kubeconfig --region $AWS_REGION --name petclinic-$ENVIRONMENT
    
    echo -e "${GREEN}✅ kubectl configured${NC}"
}

# Function to deploy application
deploy_application() {
    echo -e "${YELLOW}📦 Deploying application...${NC}"
    
    # Create RDS endpoint secret
    kubectl create secret generic rds-endpoint \
        --from-literal=endpoint=$RDS_ENDPOINT \
        -n petclinic \
        --dry-run=client -o yaml | kubectl apply -f -
    
    # Deploy Kubernetes manifests
    kubectl apply -f $K8S_DIR/namespace.yaml
    kubectl apply -f $K8S_DIR/secret.yaml
    kubectl apply -f $K8S_DIR/configmap.yaml
    kubectl apply -f $K8S_DIR/deployment.yaml
    kubectl apply -f $K8S_DIR/service.yaml
    kubectl apply -f $K8S_DIR/ingress.yaml
    
    # Wait for deployment
    echo "Waiting for deployment to be ready..."
    kubectl rollout status deployment/petclinic-app -n petclinic --timeout=300s
    
    echo -e "${GREEN}✅ Application deployed successfully${NC}"
}

# Function to verify deployment
verify_deployment() {
    echo -e "${YELLOW}🔍 Verifying deployment...${NC}"
    
    # Check pods
    echo "Checking pods..."
    kubectl get pods -n petclinic
    
    # Check services
    echo "Checking services..."
    kubectl get services -n petclinic
    
    # Check ingress
    echo "Checking ingress..."
    kubectl get ingress -n petclinic
    
    # Get application URL
    ALB_DNS=$(kubectl get ingress petclinic-ingress -n petclinic -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || echo "Not available yet")
    
    echo -e "${GREEN}✅ Deployment verification complete${NC}"
    echo "Application URL: http://$ALB_DNS"
    echo "Note: Add 'petclinic.local' to your /etc/hosts file pointing to the ALB DNS"
}

# Function to show cleanup instructions
show_cleanup() {
    echo -e "${YELLOW}🧹 To clean up resources, run:${NC}"
    echo "cd $TF_DIR && terraform destroy -var=\"aws_region=$AWS_REGION\" -var=\"environment=$ENVIRONMENT\""
}

# Main execution
main() {
    check_prerequisites
    deploy_infrastructure
    configure_kubectl
    deploy_application
    verify_deployment
    show_cleanup
    
    echo -e "${GREEN}🎉 Deployment completed successfully!${NC}"
}

# Run main function
main "$@"