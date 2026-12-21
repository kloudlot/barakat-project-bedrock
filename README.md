# Project Bedrock — Online Boutique on AWS EKS

Deployment of Google Cloud Platform's Online Boutique microservices demo
(v0.10.7) on Amazon EKS using Terraform, Amazon ECR, ElastiCache Redis,
AWS Load Balancer Controller, Helm, and GitHub Actions.

## Architecture

The solution provisions the following AWS resources:

- A VPC with CIDR `10.0.0.0/16` across two Availability Zones.
- Two public subnets and two private subnets.
- One NAT Gateway for private subnet outbound connectivity.
- An Amazon EKS 1.37 cluster with a managed node group of three `t3.medium` nodes.
- Eleven Amazon ECR repositories for the Online Boutique microservices.
- Amazon ElastiCache Redis for cart storage.
- AWS Secrets Manager for Redis connection configuration.
- AWS Application Load Balancer provisioned through Kubernetes Ingress.
- Prometheus, Grafana, and Alertmanager through kube-prometheus-stack.
- GitHub Actions authentication to AWS using OpenID Connect (OIDC).

The application runs in the `online-boutique` namespace. Monitoring runs in
the `monitoring` namespace.

## Prerequisites

Install and configure the following tools:

- AWS CLI
- Terraform
- kubectl
- Helm
- Docker
- Git

You also need:

- An AWS account with permissions to provision the required resources.
- An AWS CLI profile or environment credentials configured for that account.
- Access to the GitHub repository.

Confirm your AWS identity:

\`\`\`bash
aws sts get-caller-identity
\`\`\`

## Rehearsal on the AWS Emulator

The Terraform configuration supports an emulator mode for rehearsing
infrastructure provisioning without creating the production AWS resources.

The emulator configuration is in `terraform/emulator.tfvars`.

Build and start the emulator using the supplied Dockerfile:

\`\`\`bash
docker build -f Dockerfile.emulator -t aws-emulator .
\`\`\`

Start the emulator using the required local port and credentials configured
for your environment.

Initialize Terraform with the emulator configuration:

\`\`\`bash
cd terraform
terraform init -reconfigure
terraform plan -var-file=emulator.tfvars
terraform apply -var-file=emulator.tfvars
terraform plan -var-file=emulator.tfvars
\`\`\`

The final plan should report no changes after a successful apply.

The rehearsal evidence is stored in:

- `evidence/emulator-apply.txt`
- `evidence/emulator-replan.txt`

Return to the repository root:

\`\`\`bash
cd ..
\`\`\`

## Deploy

### 1. Provision AWS infrastructure

The Terraform backend uses an encrypted S3 bucket with state locking.
The backend bucket must exist before initializing Terraform.

\`\`\`bash
cd terraform
terraform init
terraform validate
terraform plan
terraform apply
\`\`\`

### 2. Configure kubectl

\`\`\`bash
aws eks update-kubeconfig \
  --region us-east-1 \
  --name project-bedrock-cluster

kubectl get nodes
\`\`\`

Confirm that all three worker nodes are Ready before proceeding.

### 3. Build and push application images

The application source is based on the official Online Boutique v0.10.7 release.
The build script builds and pushes all eleven microservice images to Amazon ECR.

From the repository root:

\`\`\`bash
cd ..
export AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
export DOCKER_CONFIG=/tmp/docker-ecr-config
\`\`\`

Authenticate Docker to ECR:

\`\`\`bash
mkdir -p "$DOCKER_CONFIG"

aws ecr get-login-password --region us-east-1 | \
  sudo docker --config "$DOCKER_CONFIG" login \
  --username AWS \
  --password-stdin \
  "${AWS_ACCOUNT_ID}.dkr.ecr.us-east-1.amazonaws.com"
\`\`\`

Build and push the images:

\`\`\`bash
sudo --preserve-env=AWS_ACCOUNT_ID,DOCKER_CONFIG ./build-and-push.sh
\`\`\`

### 4. Deploy the AWS Load Balancer Controller

The controller uses the IAM role and EKS Pod Identity association provisioned
by Terraform.

Install the controller:

\`\`\`bash
helm repo add eks https://aws.github.io/eks-charts
helm repo update

helm upgrade --install aws-load-balancer-controller \
  eks/aws-load-balancer-controller \
  --namespace kube-system \
  --set clusterName=project-bedrock-cluster \
  --set region=us-east-1 \
  --set vpcId="$(cd terraform && terraform output -raw vpc_id)" \
  --set serviceAccount.create=true \
  --set serviceAccount.name=aws-load-balancer-controller
\`\`\`

Wait for the controller:

\`\`\`bash
kubectl rollout status deployment/aws-load-balancer-controller \
  -n kube-system
\`\`\`

### 5. Deploy Online Boutique

Deploy the application using the EKS-specific Helm values:

\`\`\`bash
helm upgrade --install onlineboutique ./helm-chart \
  --namespace online-boutique \
  --create-namespace \
  -f helm/values-eks.yaml
\`\`\`

Apply the Application Load Balancer Ingress:

\`\`\`bash
kubectl apply -f k8s/ingress.yaml
kubectl get pods -n online-boutique
kubectl get ingress -n online-boutique
\`\`\`

Wait for the Ingress ADDRESS to be populated. Use that address to access
the Online Boutique storefront.

### 6. Deploy monitoring

Install the Prometheus and Grafana stack:

\`\`\`bash
helm repo add prometheus-community \
  https://prometheus-community.github.io/helm-charts

helm repo update

helm upgrade --install kps \
  prometheus-community/kube-prometheus-stack \
  --namespace monitoring \
  --create-namespace \
  -f monitoring/kps-values.yaml
\`\`\`

Verify the monitoring components:

\`\`\`bash
kubectl get pods -n monitoring
\`\`\`

## Pipeline

The repository includes GitHub Actions workflows under
`.github/workflows/`.

The intended CI/CD integration uses GitHub's OIDC identity provider to
authenticate to AWS without storing long-lived AWS access keys in GitHub
Secrets.

The Terraform workflow handles infrastructure validation and deployment.
The application workflow builds and publishes the microservice images to
Amazon ECR and deploys the application to EKS.

The GitHub Actions IAM role is:

\`bedrock-github-actions\`

Configure the repository workflow to assume the role using its ARN from
the Terraform output:

\`\`\`bash
cd terraform
terraform output -raw github_actions_role_arn
\`\`\`

## Teardown

Remove the Kubernetes Ingress first so that the AWS Load Balancer Controller
can delete the provisioned Application Load Balancer:

\`\`\`bash
kubectl delete -f k8s/ingress.yaml
\`\`\`

Wait until the associated ALB has been deleted before removing the controller.

Uninstall the Helm releases:

\`\`\`bash
helm uninstall kps -n monitoring
helm uninstall onlineboutique -n online-boutique
helm uninstall aws-load-balancer-controller -n kube-system
\`\`\`

After confirming that the Kubernetes resources and load balancer have been
removed, destroy the Terraform-managed AWS infrastructure:

\`\`\`bash
cd terraform
terraform destroy
\`\`\`

Keep the infrastructure available for the required grading period. Only
perform teardown when it is safe to do so and the grading process no longer
requires the deployed environment.
