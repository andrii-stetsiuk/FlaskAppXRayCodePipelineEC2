# FlaskAppXRay Architecture

## System Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────────────────┐
│                                    Internet                                     │
└─────────────────────────┬───────────────────────────────────────────────────────┘
                          │
┌─────────────────────────▼───────────────────────────────────────────────────────┐
│                         Application Load Balancer                              │
│                         (AWS ALB - Public Subnets)                             │
└─────────────────────────┬───────────────────────────────────────────────────────┘
                          │
┌─────────────────────────▼───────────────────────────────────────────────────────┐
│                        EC2 Auto Scaling Group                                 │
│  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────┐                │
│  │   EC2 Instance  │  │   EC2 Instance  │  │   EC2 Instance  │                │
│  │                 │  │                 │  │                 │                │
│  │  ┌───────────┐  │  │  ┌───────────┐  │  │  ┌───────────┐  │                │
│  │  │Flask App  │  │  │  │Flask App  │  │  │  │Flask App  │  │                │
│  │  │+ X-Ray    │  │  │  │+ X-Ray    │  │  │  │+ X-Ray    │  │                │
│  │  │Daemon     │  │  │  │Daemon     │  │  │  │Daemon     │  │                │
│  │  └───────────┘  │  │  └───────────┘  │  │  └───────────┘  │                │
│  └─────────────────┘  └─────────────────┘  └─────────────────┘                │
└─────────────────────────┬───────────────────────────────────────────────────────┘
                          │
┌─────────────────────────▼───────────────────────────────────────────────────────┐
│                        ElastiCache Redis                                       │
│                      (Private Subnets)                                         │
└─────────────────────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────────────────────┐
│                              CodePipeline CI/CD                                │
│                                                                                 │
│  ┌─────────────┐    ┌─────────────┐    ┌─────────────┐                         │
│  │   Source    │───▶│    Build    │───▶│   Deploy    │                         │
│  │             │    │             │    │             │                         │
│  │ S3 Bucket   │    │ CodeBuild   │    │ ECS Service │                         │
│  │ (Source)    │    │ + ECR Push  │    │ Update      │                         │
│  └─────────────┘    └─────────────┘    └─────────────┘                         │
│         │                   │                   │                              │
│         ▼                   ▼                   ▼                              │
│  ┌─────────────┐    ┌─────────────┐    ┌─────────────┐                         │
│  │ S3 Artifacts│    │ ECR Registry│    │ EC2 Auto   │                         │
│  │ Bucket      │    │ (Docker     │    │ Scaling    │                         │
│  │             │    │  Images)    │    │ Group      │                         │
│  └─────────────┘    └─────────────┘    └─────────────┘                         │
└─────────────────────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────────────────────┐
│                            Monitoring & Logging                                │
│                                                                                 │
│  ┌─────────────┐    ┌─────────────┐    ┌─────────────┐                         │
│  │ AWS X-Ray   │    │CloudWatch   │    │CloudWatch   │                         │
│  │ Tracing     │    │ Logs        │    │ Metrics     │                         │
│  │             │    │             │    │             │                         │
│  │ - Request   │    │ - EC2 Logs  │    │ - ALB       │                         │
│  │   Tracing   │    │ - CodeBuild │    │   Metrics   │                         │
│  │ - Service   │    │   Logs      │    │ - EC2       │                         │
│  │   Map       │    │ - Lambda    │    │   Metrics   │                         │
│  │ - Error     │    │   Logs      │    │ - Redis     │                         │
│  │   Analysis  │    │             │    │   Metrics   │                         │
│  └─────────────┘    └─────────────┘    └─────────────┘                         │
└─────────────────────────────────────────────────────────────────────────────────┘
```

## Network Architecture

```
┌─────────────────────────────────────────────────────────────────────────────────┐
│                                   VPC                                           │
│                            (10.0.0.0/16)                                       │
│                                                                                 │
│  ┌─────────────────────────────────────────────────────────────────────────┐   │
│  │                              Public Subnets                             │   │
│  │                                                                         │   │
│  │  ┌─────────────────┐              ┌─────────────────┐                   │   │
│  │  │   AZ-1 Public   │              │   AZ-2 Public   │                   │   │
│  │  │   (10.0.1.0/24) │              │   (10.0.2.0/24) │                   │   │
│  │  │                 │              │                 │                   │   │
│  │  │ - Internet GW   │              │ - Internet GW   │                   │   │
│  │  │ - NAT Gateway   │              │ - NAT Gateway   │                   │   │
│  │  │ - ALB           │              │ - ALB           │                   │   │
│  │  └─────────────────┘              └─────────────────┘                   │   │
│  └─────────────────────────────────────────────────────────────────────────┘   │
│                                                                                 │
│  ┌─────────────────────────────────────────────────────────────────────────┐   │
│  │                              Private Subnets                            │   │
│  │                                                                         │   │
│  │  ┌─────────────────┐              ┌─────────────────┐                   │   │
│  │  │   AZ-1 Private  │              │   AZ-2 Private  │                   │   │
│  │  │   (10.0.3.0/24) │              │   (10.0.4.0/24) │                   │   │
│  │  │                 │              │                 │                   │   │
│  │  │ - EC2 Instances │              │ - EC2 Instances │                   │   │
│  │  │ - Redis         │              │ - Redis         │                   │   │
│  │  │ - Lambda        │              │                 │                   │   │
│  │  └─────────────────┘              └─────────────────┘                   │   │
│  └─────────────────────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────────────────────┘
```

## Security Architecture

```
┌─────────────────────────────────────────────────────────────────────────────────┐
│                                Security Layers                                  │
│                                                                                 │
│  ┌─────────────────────────────────────────────────────────────────────────┐   │
│  │                           Network Security                              │   │
│  │                                                                         │   │
│  │  ┌─────────────────┐              ┌─────────────────┐                   │   │
│  │  │  Security Groups│              │   NACLs         │                   │   │
│  │  │                 │              │                 │                   │   │
│  │  │ - ALB: 80,443   │              │ - Subnet-level  │                   │   │
│  │  │ - EC2: 5000,22  │              │   filtering     │                   │   │
│  │  │ - Redis: 6379   │              │ - Additional    │                   │   │
│  │  │ - X-Ray: 2000   │              │   protection    │                   │   │
│  │  └─────────────────┘              └─────────────────┘                   │   │
│  └─────────────────────────────────────────────────────────────────────────┘   │
│                                                                                 │
│  ┌─────────────────────────────────────────────────────────────────────────┐   │
│  │                           Access Control                               │   │
│  │                                                                         │   │
│  │  ┌─────────────────┐              ┌─────────────────┐                   │   │
│  │  │   IAM Roles     │              │   IAM Policies  │                   │   │
│  │  │                 │              │                 │                   │   │
│  │  │ - EC2 Instance  │              │ - Minimal       │                   │   │
│  │  │ - CodePipeline  │              │   permissions   │                   │   │
│  │  │ - CodeBuild     │              │ - Principle of  │                   │   │
│  │  │ - Lambda        │              │   least privilege│                   │   │
│  │  └─────────────────┘              └─────────────────┘                   │   │
│  └─────────────────────────────────────────────────────────────────────────┘   │
│                                                                                 │
│  ┌─────────────────────────────────────────────────────────────────────────┐   │
│  │                           Data Protection                               │   │
│  │                                                                         │   │
│  │  ┌─────────────────┐              ┌─────────────────┐                   │   │
│  │  │   Encryption    │              │   Secrets Mgmt  │                   │   │
│  │  │                 │              │                 │                   │   │
│  │  │ - S3: KMS       │              │ - Redis Auth    │                   │   │
│  │  │ - ECR: AES256   │              │ - GitHub Token  │                   │   │
│  │  │ - Transit: TLS  │              │ - API Keys      │                   │   │
│  │  │ - At Rest: AES  │              │                 │                   │   │
│  │  └─────────────────┘              └─────────────────┘                   │   │
│  └─────────────────────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────────────────────┘
```

## Data Flow

```
User Request → ALB → EC2 Instance → Redis → AWS X-Ray
     ↓              ↓         ↓        ↓         ↓
   Response ←───────┴─────────┴────────┴─────────┘
     ↓
  CloudWatch Logs

Code Change → S3 → CodePipeline → CodeBuild → ECR → EC2
     ↓         ↓        ↓           ↓        ↓      ↓
   Trigger ←───┴────────┴───────────┴────────┴──────┘
     ↓
  Lambda Function
```

## Component Details

### Application Layer
- **Flask App**: Python web application with REST API
- **Redis**: In-memory data store for session/cache data
- **X-Ray Daemon**: Sidecar container for distributed tracing

### Infrastructure Layer
- **EC2 Auto Scaling Group**: Scalable compute instances
- **Application Load Balancer**: High availability load distribution
- **ElastiCache Redis**: Managed Redis service
- **VPC**: Isolated network environment

### CI/CD Layer
- **CodePipeline**: Orchestrates the deployment pipeline
- **CodeBuild**: Builds and tests the application
- **ECR**: Stores Docker images
- **Lambda**: Triggers pipeline on code changes

### Monitoring Layer
- **AWS X-Ray**: Distributed tracing and performance analysis
- **CloudWatch**: Centralized logging and monitoring
- **ALB Metrics**: Load balancer performance metrics
- **EC2 Metrics**: Instance and Auto Scaling metrics

## Scaling Strategy

### Horizontal Scaling
- **EC2 Auto Scaling Group**: Auto-scaling based on CPU/memory utilization
- **ALB**: Automatically distributes traffic across healthy instances
- **Redis**: Cluster mode for high availability

### Vertical Scaling
- **EC2 Instances**: Instance type can be changed for more CPU/memory
- **CodeBuild**: Compute type can be upgraded for faster builds

### Cost Optimization
- **EC2 Spot Instances**: Use spot instances for non-critical workloads
- **Auto Scaling**: Scale down during low usage periods
- **S3 Lifecycle**: Automatically archive old artifacts
- **ECR Lifecycle**: Remove old Docker images
