# Spring PetClinic AWS Deployment

This project deploys Spring PetClinic application on AWS using Terraform and Kubernetes.

## What's included

- AWS Terraform infrastructure code
- Kubernetes manifests
- Deployment scripts

## How to deploy on AWS

1. Install Terraform and AWS CLI
2. Configure AWS credentials
3. Run terraform init in terraform folder
4. Run terraform apply to create infrastructure
5. Deploy application with kubectl apply -f kubernetes/

## Folders

- aws/ - AWS infrastructure code
- kubernetes/ - Application deployment files
