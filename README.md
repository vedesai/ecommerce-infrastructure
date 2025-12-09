# Crest & Thread E-commerce Infrastructure

AWS Infrastructure as Code for the Crest & Thread E-commerce platform.

## Architecture

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              AWS Cloud (us-east-1)                          │
│  ┌───────────────────────────────────────────────────────────────────────┐  │
│  │                           VPC (10.0.0.0/16)                           │  │
│  │                                                                       │  │
│  │  ┌─────────────────────┐    ┌─────────────────────────────────────┐  │  │
│  │  │   Public Subnets    │    │         Private Subnets             │  │  │
│  │  │  (10.0.1.0/24, etc) │    │      (10.0.10.0/24, etc)            │  │  │
│  │  │                     │    │                                     │  │  │
│  │  │  ┌───────────────┐  │    │  ┌─────────────┐  ┌──────────────┐ │  │  │
│  │  │  │     ALB       │  │    │  │ ECS Fargate │  │ RDS PostgreSQL│ │  │  │
│  │  │  │  (Backend)    │──┼────┼──│  (Backend)  │  │  (Database)  │ │  │  │
│  │  │  └───────────────┘  │    │  └─────────────┘  └──────────────┘ │  │  │
│  │  │                     │    │                                     │  │  │
│  │  │  ┌───────────────┐  │    │  ┌─────────────────────────────┐   │  │  │
│  │  │  │  NAT Gateway  │──┼────┼──│   (Outbound Internet)       │   │  │  │
│  │  │  └───────────────┘  │    │  └─────────────────────────────┘   │  │  │
│  │  └─────────────────────┘    └─────────────────────────────────────┘  │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
│                                                                             │
│  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────────────────┐  │
│  │   CloudFront    │  │       S3        │  │           ECR               │  │
│  │  (CDN/Frontend) │──│ (Static Assets) │  │   (Container Registry)      │  │
│  └─────────────────┘  └─────────────────┘  └─────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────────────┘
```

## CloudFormation Stacks

| Stack | Description | Resources |
|-------|-------------|----------|
| `network-stack.yaml` | VPC, subnets, NAT gateway, security groups | VPC, 6 subnets, NAT GW, route tables |
| `frontend-stack.yaml` | S3 bucket, CloudFront distribution | S3, CloudFront, OAC |
| `backend-stack.yaml` | ECS Fargate, ALB, ECR, auto-scaling | ECS, ALB, ECR, IAM roles |

## Prerequisites

- AWS CLI v2 configured with `vedesai-mcp-iac` profile
- Docker (for backend deployment)
- Node.js 20+ (for frontend deployment)
- Java 21 (for backend build)

## Deployment

### Manual Deployment

```bash
# Deploy all stacks
./scripts/deploy.sh dev all

# Deploy specific component
./scripts/deploy.sh dev network
./scripts/deploy.sh dev frontend
./scripts/deploy.sh dev backend
```

### CI/CD (GitHub Actions)

Workflows are triggered automatically on push to main branch:
- `frontend-deploy.yml` - Triggered on changes to `frontend/**`
- `backend-deploy.yml` - Triggered on changes to `backend/**`

### Required GitHub Secrets

| Secret | Description |
|--------|-------------|
| `AWS_ROLE_ARN` | IAM role ARN for OIDC authentication |
| `AWS_ACCOUNT_ID` | AWS account ID |

## Stack Deployment Order

1. **network-stack** (~5 minutes)
2. **frontend-stack** (~5 minutes) - Independent
3. **backend-stack** (~10 minutes) - Depends on network-stack

## Outputs

After deployment, the following URLs will be available:

- **Frontend**: `https://<cloudfront-domain>.cloudfront.net`
- **Backend API**: `http://<alb-dns-name>`

## Cost Optimization

- ECS uses FARGATE_SPOT for cost savings
- CloudFront uses PriceClass_100 (US, Canada, Europe)
- Auto-scaling based on CPU utilization (70% target)

## License

Proprietary - Crest & Thread
