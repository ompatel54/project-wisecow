# Wisecow: End-to-End DevOps CI/CD Project on AWS EKS

[![Wisecow CI/CD Pipeline](https://github.com/ompatel54/project-wisecow/actions/workflows/deploy.yml/badge.svg)](https://github.com/ompatel54/project-wisecow/actions/workflows/deploy.yml)

An end-to-end DevOps project that containerizes an application, deploys it to Amazon Elastic Kubernetes Service (EKS), exposes it through an AWS Application Load Balancer, configures HTTPS, and automates deployment with GitHub Actions.

The pipeline uses Docker, Amazon Elastic Container Registry (ECR), Amazon EKS, Kubernetes, Helm, the AWS Load Balancer Controller, IAM and GitHub Actions.

Whenever a developer pushes changes to the `main` branch, GitHub Actions builds a new Docker image, pushes it to Amazon ECR and deploys the updated application to the EKS cluster.

---

## Table of contents

1. [Project objectives](#1-project-objectives)
2. [Architecture overview](#2-architecture-overview)
3. [Technologies used](#3-technologies-used)
4. [Repository structure](#4-repository-structure)
5. [Prerequisites](#5-prerequisites)
6. [Understanding the application](#6-understanding-the-application)
7. [Build order at a glance](#7-build-order-at-a-glance)
8. [Step 1: Containerize the application with Docker](#step-1-containerize-the-application-with-docker)
9. [Step 2: Prepare the AWS infrastructure](#step-2-prepare-the-aws-infrastructure)
10. [Step 3: Tag the subnets for load balancer discovery](#step-3-tag-the-subnets-for-load-balancer-discovery)
11. [Step 4: Create the Amazon ECR repository](#step-4-create-the-amazon-ecr-repository)
12. [Step 5: Create the Kubernetes Deployment](#step-5-create-the-kubernetes-deployment)
13. [Step 6: Create the Kubernetes Service](#step-6-create-the-kubernetes-service)
14. [Step 7: IAM for the AWS Load Balancer Controller (IRSA)](#step-7-iam-for-the-aws-load-balancer-controller-irsa)
15. [Step 8: Install the AWS Load Balancer Controller with Helm](#step-8-install-the-aws-load-balancer-controller-with-helm)
16. [Step 9: Configure TLS with ACM](#step-9-configure-tls-with-acm)
17. [Step 10: Configure the Ingress and ALB](#step-10-configure-the-ingress-and-alb)
18. [Step 11: Verify the manual deployment](#step-11-verify-the-manual-deployment)
19. [Step 12: Push the project to GitHub](#step-12-push-the-project-to-github)
20. [Step 13: IAM for GitHub Actions (OIDC)](#step-13-iam-for-github-actions-oidc)
21. [Step 14: The GitHub Actions workflow](#step-14-the-github-actions-workflow)
22. [Step 15: Test the complete pipeline](#step-15-test-the-complete-pipeline)
23. [IAM permission flow summary](#iam-permission-flow-summary)
24. [Useful commands](#useful-commands)
25. [Security considerations](#security-considerations)
26. [Improvements for production readiness](#improvements-for-production-readiness)
27. [Final project results](#final-project-results)
28. [Conclusion](#conclusion)
29. [References](#references)

---

# 1. Project objectives

The main requirements were:

1. Containerize the Wisecow application using Docker.
2. Deploy the application to Kubernetes.
3. Expose the application through a Kubernetes Service.
4. Configure external access using a Kubernetes Ingress.
5. Provision an AWS Application Load Balancer with the AWS Load Balancer Controller.
6. Configure HTTPS/TLS using AWS Certificate Manager (ACM).
7. Automate Docker image building and publishing with GitHub Actions.
8. Automatically deploy updated application versions to Amazon EKS.
9. Authenticate to AWS with GitHub OIDC instead of permanent access keys.

### Final outcome

- A containerized Wisecow application running on Amazon EKS.
- A Kubernetes Deployment, Service and Ingress.
- An AWS Application Load Balancer with an HTTPS endpoint (ACM).
- An automated GitHub Actions CI/CD pipeline that publishes images to Amazon ECR and deploys them to EKS.

---

# 2. Architecture overview

### Simple architecture diagram

```mermaid
flowchart LR
    Dev["Developer"] -->|git push| GH["GitHub"]
    GH --> GA["GitHub Actions"]
    GA -->|build and push image| ECR[("Amazon ECR")]
    GA -->|deploy| EKS["Amazon EKS<br/>Wisecow Pod"]
    ECR -.->|image| EKS
    User["User"] -->|HTTPS| ALB["Application<br/>Load Balancer"]
    ALB --> EKS
```

In short: a push to GitHub starts the pipeline, which builds the image, stores it in ECR and deploys it to EKS. Users reach the app through the load balancer over HTTPS.

### Application and CI/CD architecture

```text
DEVELOPER
    |  git push
    v
GITHUB REPOSITORY
    v
GITHUB ACTIONS
    v
CHECKOUT SOURCE
    v
GITHUB OIDC AUTHENTICATION
    v
AWS STS
    v
AWS IAM ROLE
    v
TEMPORARY CREDENTIALS
    v
AMAZON ECR  (Docker image)
    v
AMAZON EKS
    v
KUBERNETES API
    v
DEPLOYMENT -> POD -> WISECOW APP
```

### Application traffic architecture

```text
USER
  |  HTTPS :443
  v
APPLICATION LOAD BALANCER
  v
INGRESS RESOURCE
  v
KUBERNETES SERVICE
  v
WISECOW POD
  v
WISECOW CONTAINER (port 4499)
```

### Component responsibilities

| Component | Responsibility |
|---|---|
| GitHub | Stores the source code and configuration files |
| GitHub Actions | Automates CI/CD |
| Docker | Builds the application container image |
| Amazon ECR | Stores Docker images |
| Amazon EKS | Provides the managed Kubernetes environment |
| Kubernetes Deployment | Manages application Pods |
| Kubernetes Service | Provides a stable endpoint for the Pods |
| Kubernetes Ingress | Defines external HTTP/HTTPS routing |
| Helm | Installs and manages the AWS Load Balancer Controller |
| AWS Load Balancer Controller | Creates and manages AWS load balancer resources from Kubernetes configuration |
| Application Load Balancer | Receives and routes external traffic |
| AWS IAM | Manages AWS identity and permissions |
| GitHub OIDC | Secure identity federation between GitHub Actions and AWS |
| AWS STS | Issues temporary AWS credentials |
| ACM | Manages the TLS certificate used by the ALB |

---

# 3. Technologies used

| Technology | Purpose |
|---|---|
| Ubuntu 24.04 | Docker base image |
| Bash | Wisecow application |
| Docker | Containerization |
| Git and GitHub | Version control and source repository |
| GitHub Actions | CI/CD automation |
| AWS IAM and STS | Identity, permissions and temporary credentials |
| Amazon ECR | Container image registry |
| Amazon EKS | Managed Kubernetes |
| Kubernetes and kubectl | Container orchestration and management |
| Helm | Kubernetes package management |
| AWS Load Balancer Controller | ALB provisioning |
| AWS Application Load Balancer | External traffic management |
| AWS Certificate Manager | TLS certificate management |
| OpenSSL | Self-signed certificate generation |

---

# 4. Repository structure

```text
project-wisecow/
│
├── .github/
│   └── workflows/
│       └── deploy.yml
│
├── tls/
│   ├── tls.crt
│   └── tls.key
│
├── .dockerignore
├── .gitignore
│
├── Dockerfile
├── wisecow.sh
│
├── deployment.yml
├── service.yml
├── ingress.yml
│
├── LICENSE
└── README.md
```

| File | Description |
|---|---|
| `Dockerfile` | Defines how the Wisecow Docker image is built |
| `wisecow.sh` | Application source code |
| `deployment.yml` | Kubernetes Deployment |
| `service.yml` | Kubernetes Service |
| `ingress.yml` | External routing through the AWS ALB |
| `.github/workflows/deploy.yml` | The CI/CD pipeline |
| `.dockerignore` | Excludes unnecessary files from the Docker build context |
| `.gitignore` | Prevents sensitive and unnecessary files from being committed |
| `tls/tls.crt` | Self-signed certificate used in this implementation |
| `tls/tls.key` | Corresponding private key. **Must not be committed** |

> **Security note:** the TLS private key must remain private. `.gitignore` excludes `tls/tls.key`. Never upload private keys to GitHub.

---

# 5. Prerequisites

### Local machine

Install Git, Docker, AWS CLI, kubectl, Helm, and OpenSSL (only if you generate a new self-signed certificate).

Commands are written for Windows PowerShell (the backtick `` ` `` continues a command on the next line; in Bash use `\`). Replace values such as `ACCOUNT_ID` with your own.

```powershell
git --version
docker --version
aws --version
kubectl version --client
helm version
```

On Windows, Helm can be installed with:

```powershell
winget install -e --id Helm.Helm
```

### AWS requirements

Permission to create and configure: VPC resources, an EKS cluster and node group, ECR repositories, IAM roles and policies, EKS access entries, ACM certificates, and Elastic Load Balancing resources.

### GitHub requirements

A GitHub account, a repository containing this project, GitHub Actions enabled, and permission to configure repository variables.

---

# 6. Understanding the application

The application is **Wisecow**: https://github.com/nyrahul/wisecow

It is a Bash application that serves random cow-related wisdom through a web interface. It listens on port **4499**, and the Docker container and Kubernetes configuration must use the same port.

---

# 7. Build order at a glance

The order matters, because later steps depend on earlier ones.

| Step | What you do | Why it comes here |
|---|---|---|
| 1 | Containerize with Docker | You need a working image before anything else |
| 2 | Prepare the VPC, subnets and EKS cluster | The platform everything runs on |
| 3 | Tag the subnets | The load balancer controller finds subnets by tag |
| 4 | Create the ECR repository and push the image | Kubernetes pulls the image from ECR |
| 5 | Create the Deployment | Runs the Pods |
| 6 | Create the Service | Gives the Pods a stable endpoint |
| 7 | IAM for the controller (IRSA) | The controller needs AWS permissions before it is installed |
| 8 | Install the controller with Helm | The Ingress needs a controller to act on it |
| 9 | TLS certificate in ACM | The Ingress references the certificate ARN |
| 10 | Create the Ingress | The controller builds the ALB |
| 11 | Verify the manual deployment | Prove the platform works before automating it |
| 12 | Push the project to GitHub | The pipeline lives in the repository |
| 13 | IAM for GitHub Actions | Pipeline access to ECR and EKS, with no stored keys |
| 14 | Add the workflow | Automates build, push and deploy |
| 15 | Test the pipeline | Prove the automation works end to end |

---

# Step 1: Containerize the application with Docker

### Why Docker?

The application depends on Linux utilities. Running it on different machines can give different results if dependencies are missing. Docker packages the application and its dependencies into a portable image.

### Dockerfile

```dockerfile
FROM ubuntu:24.04

WORKDIR /app

RUN apt-get update && apt-get install -y \
    bash \
    dos2unix \
    cowsay \
    fortune \
    netcat-openbsd \
    && rm -rf /var/lib/apt/lists/*

ENV PATH="/usr/games:/usr/bin:${PATH}"

COPY wisecow.sh .

RUN chmod +x wisecow.sh

RUN dos2unix wisecow.sh

EXPOSE 4499

CMD ["./wisecow.sh"]
```

| Instruction | Purpose |
|---|---|
| `FROM ubuntu:24.04` | Base image |
| `WORKDIR /app` | Working directory inside the container |
| `RUN apt-get install ...` | Installs `bash`, `dos2unix` (converts Windows line endings to Linux), `cowsay`, `fortune` and `netcat-openbsd` |
| `ENV PATH=...` | Makes utilities under `/usr/games` available |
| `COPY` and `chmod +x` | Copies the script and makes it executable |
| `RUN dos2unix` | Converts Windows CRLF line endings to Linux LF |
| `EXPOSE 4499` | Documents the application port |
| `CMD` | Starts the application |

### Build and test locally

```powershell
docker build -t wisecow-local:test .
docker run -d --name wisecow-test -p 4499:4499 wisecow-local:test
docker ps
docker logs wisecow-test
```

The logs should show:

```text
Wisdom served on port=4499...
```

Open `http://localhost:4499`. When it responds, clean up:

```powershell
docker stop wisecow-test
docker rm wisecow-test
```

---

# Step 2: Prepare the AWS infrastructure

Amazon EKS runs the containerized application, so the AWS networking and compute infrastructure comes first.

### 2.1 VPC

A VPC is an isolated network inside AWS. This project used region `ap-south-1`. The VPC holds the subnets needed by EKS and the load balancer controller.

### 2.2 Subnets

Three subnets across Availability Zones (more than one AZ improves availability, and an internet-facing ALB needs at least two):

| Subnet | Availability Zone |
|---|---|
| Subnet A | ap-south-1a |
| Subnet B | ap-south-1b |
| Subnet C | ap-south-1c |

Use suitable CIDR ranges, and make sure the subnets belong to the EKS VPC.

### 2.3 Internet Gateway and public subnets

Public subnet route tables need an internet route:

```text
Destination: 0.0.0.0/0
Target:      igw-xxxxxxxx
```

A public subnet has a route to an Internet Gateway; a private subnet does not (it can use a NAT Gateway for outbound access). An Internet Gateway route alone does not make every resource publicly reachable: public addressing and security rules also matter. For an internet-facing ALB, the controller needs eligible **public** subnets.

### 2.4 Security groups

Configure rules for:

- ALB inbound HTTP (80) and HTTPS (443).
- Traffic between the ALB and the EKS workloads.
- Administrative access only where required. Do not expose SSH to the whole internet.

### 2.5 Create the EKS cluster

Create an EKS cluster in the VPC:

```text
Cluster name: project-v1
Region:       ap-south-1
```

Add worker nodes, for example a managed node group, and confirm the nodes join the cluster and become Ready.

> This repository contains no Terraform or CloudFormation templates. The VPC and EKS infrastructure are created separately, so create them before continuing.

### 2.6 Configure kubectl

```powershell
aws eks update-kubeconfig --region ap-south-1 --name project-v1
kubectl get nodes
```

The worker nodes should appear with status `Ready`.

---

# Step 3: Tag the subnets for load balancer discovery

The AWS Load Balancer Controller finds subnets by tag. For an internet-facing ALB, tag the eligible public subnets:

| Tag key | Value | Meaning |
|---|---|---|
| `kubernetes.io/role/elb` | `1` | Subnet is eligible for internet-facing load balancers |
| `kubernetes.io/cluster/project-v1` | `shared` | Subnet is associated with this cluster |

```powershell
aws ec2 create-tags --region ap-south-1 `
  --resources <SUBNET_ID_1> <SUBNET_ID_2> <SUBNET_ID_3> `
  --tags Key=kubernetes.io/role/elb,Value=1 Key=kubernetes.io/cluster/project-v1,Value=shared
```

Replace the cluster name if you use a different cluster. Routing through an Internet Gateway and these tags are separate requirements, and both are needed.

---

# Step 4: Create the Amazon ECR repository

Amazon Elastic Container Registry is a managed registry that stores the Docker images Kubernetes pulls.

```text
Repository name: wisecow-ecr
Region:          ap-south-1
```

```powershell
aws ecr create-repository --repository-name wisecow-ecr --region ap-south-1
aws sts get-caller-identity --query Account --output text
```

The image URI format:

```text
ACCOUNT_ID.dkr.ecr.ap-south-1.amazonaws.com/wisecow-ecr:TAG
```

### Push the first image manually

```powershell
aws ecr get-login-password --region ap-south-1 | docker login --username AWS --password-stdin ACCOUNT_ID.dkr.ecr.ap-south-1.amazonaws.com

docker build -t wisecow-ecr .
docker tag wisecow-ecr:latest ACCOUNT_ID.dkr.ecr.ap-south-1.amazonaws.com/wisecow-ecr:latest
docker push ACCOUNT_ID.dkr.ecr.ap-south-1.amazonaws.com/wisecow-ecr:latest

aws ecr list-images --repository-name wisecow-ecr --region ap-south-1
```

This is the manual process the GitHub Actions pipeline automates later.

---

# Step 5: Create the Kubernetes Deployment

A Deployment keeps the desired number of application Pods running.

### `deployment.yml`

```yaml
apiVersion: apps/v1
kind: Deployment

metadata:
  name: wisecow
  namespace: default
  labels:
    app: wisecow

spec:
  replicas: 1

  selector:
    matchLabels:
      app: wisecow

  template:
    metadata:
      labels:
        app: wisecow

    spec:
      containers:
      - name: wisecow
        image: ACCOUNT_ID.dkr.ecr.ap-south-1.amazonaws.com/wisecow-ecr:latest
        ports:
        - containerPort: 4499
```

Replace `ACCOUNT_ID` with your AWS account ID.

| Field | Purpose |
|---|---|
| `replicas` | Desired number of Pods (one here) |
| `selector` | Identifies the Pods the Deployment manages |
| `template` | The Pod configuration; its labels must match the selector |
| `image` | Docker image location in ECR |
| `containerPort` | Application port inside the container |

```powershell
kubectl apply -f deployment.yml
kubectl get deployments
kubectl get pods
kubectl logs deployment/wisecow
```

---

# Step 6: Create the Kubernetes Service

Pod IP addresses change when Pods are replaced. A Service gives the Pods a stable network endpoint.

### `service.yml`

```yaml
apiVersion: v1
kind: Service

metadata:
  name: wisecow
  namespace: default

spec:
  selector:
    app: wisecow

  ports:
  - protocol: TCP
    port: 4499
    targetPort: 4499

  type: ClusterIP
```

- `port` is the port the Service exposes; `targetPort` is the port the application listens on inside the Pod. Both are `4499`.
- The type is **ClusterIP** because the Application Load Balancer is created by the Ingress and forwards straight to Pod IPs. A cloud `LoadBalancer` Service would create a second, unnecessary load balancer.

```powershell
kubectl apply -f service.yml
kubectl get services
```

---

# Step 7: IAM for the AWS Load Balancer Controller (IRSA)

### Why

The AWS Load Balancer Controller runs inside Kubernetes but must call AWS APIs to create and manage Application Load Balancers, target groups, listeners and security group rules.

Instead of attaching these permissions to the worker nodes, we use **IAM Roles for Service Accounts (IRSA)**: a specific Kubernetes Service Account assumes a specific IAM role and receives temporary credentials. No access keys are stored.

| Piece | Question it answers |
|---|---|
| OIDC provider | Does AWS trust identity tokens issued by this cluster? |
| IAM permissions policy | **What** may the role do? |
| IAM trust policy | **Who** may assume the role? |
| Service Account | Which identity does the controller Pod use? |

### 7.1 Create the EKS OIDC identity provider

IRSA uses the cluster's OIDC provider to establish trust between Kubernetes Service Accounts and IAM roles. Get the issuer URL for `project-v1`:

```powershell
aws eks describe-cluster --name project-v1 --region ap-south-1 --query "cluster.identity.oidc.issuer" --output text
```

If the provider is not yet associated, create it in IAM before continuing (IAM, Identity providers, Add provider, OpenID Connect, audience `sts.amazonaws.com`).

### 7.2 Create the IAM policy

Use the official AWS Load Balancer Controller IAM policy. It holds the permissions needed to manage AWS networking and load-balancing resources. Do not use an arbitrary policy or unrestricted permissions.

```powershell
Invoke-WebRequest `
  -Uri "https://raw.githubusercontent.com/kubernetes-sigs/aws-load-balancer-controller/v2.14.1/docs/install/iam_policy.json" `
  -OutFile "iam-policy.json"

aws iam create-policy `
  --policy-name AWSLoadBalancerControllerIAMPolicy `
  --policy-document file://iam-policy.json
```

Save the returned policy ARN.

### 7.3 Create the IAM role with its trust policy

Role name: `AmazonEKSLoadBalancerControllerRole`

The trust policy decides who may assume the role. It lets the EKS OIDC provider assume it, restricted to one Service Account:

```json
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": {
      "Federated": "arn:aws:iam::<ACCOUNT_ID>:oidc-provider/oidc.eks.ap-south-1.amazonaws.com/id/<OIDC_ID>"
    },
    "Action": "sts:AssumeRoleWithWebIdentity",
    "Condition": {
      "StringEquals": {
        "oidc.eks.ap-south-1.amazonaws.com/id/<OIDC_ID>:aud": "sts.amazonaws.com",
        "oidc.eks.ap-south-1.amazonaws.com/id/<OIDC_ID>:sub": "system:serviceaccount:kube-system:aws-load-balancer-controller"
      }
    }
  }]
}
```

| Element | Meaning |
|---|---|
| Federated principal | Trust the cluster's OIDC provider |
| `sts:AssumeRoleWithWebIdentity` | The allowed way to exchange an identity token for credentials |
| `aud` | The token must be intended for AWS STS (`sts.amazonaws.com`) |
| `sub` | Only the `aws-load-balancer-controller` Service Account in `kube-system` may assume the role |

```powershell
aws iam create-role --role-name AmazonEKSLoadBalancerControllerRole --assume-role-policy-document file://lbc-trust-policy.json
```

### 7.4 Attach the IAM policy to the role

```powershell
aws iam attach-role-policy `
  --role-name AmazonEKSLoadBalancerControllerRole `
  --policy-arn arn:aws:iam::<ACCOUNT_ID>:policy/AWSLoadBalancerControllerIAMPolicy
```

### 7.5 Create the Kubernetes Service Account and link the role

```powershell
kubectl create serviceaccount aws-load-balancer-controller -n kube-system

kubectl annotate serviceaccount aws-load-balancer-controller `
  -n kube-system `
  eks.amazonaws.com/role-arn=YOUR_LOAD_BALANCER_ROLE_ARN
```

The annotation connects the Kubernetes Service Account to the IAM role.

---

# Step 8: Install the AWS Load Balancer Controller with Helm

### Why the controller, and why Helm?

Creating an Ingress manifest does not create an AWS ALB by itself. An Ingress Controller must implement the rules. We use the **AWS Load Balancer Controller** so that AWS provisions and manages an Application Load Balancer.

**Helm** is the package manager for Kubernetes. The controller needs many Kubernetes objects, and one `helm install` creates all of them as a single release that can later be upgraded or rolled back.

### 8.1 Add the EKS Helm repository

```powershell
helm repo add eks https://aws.github.io/eks-charts
helm repo update
```

### 8.2 Install the controller

```powershell
helm install aws-load-balancer-controller eks/aws-load-balancer-controller `
  -n kube-system `
  --set clusterName=project-v1 `
  --set serviceAccount.create=false `
  --set serviceAccount.name=aws-load-balancer-controller `
  --set region=ap-south-1 `
  --set vpcId=YOUR_VPC_ID
```

| Setting | Why |
|---|---|
| `-n kube-system` | System components live in this namespace |
| `clusterName` | The EKS cluster the controller serves |
| `serviceAccount.create=false` | We already created and annotated the Service Account |
| `serviceAccount.name` | Use that existing Service Account |
| `region` | The AWS region of the cluster |
| `vpcId` | The **complete** VPC ID, including the `vpc-` prefix (for example `vpc-xxxxxxxxxxxxxxxxx`) |

Read the VPC ID from AWS instead of typing it:

```powershell
aws eks describe-cluster --name project-v1 --region ap-south-1 --query "cluster.resourcesVpcConfig.vpcId" --output text
```

### 8.3 Verify

```powershell
kubectl get deployment aws-load-balancer-controller -n kube-system
kubectl get pods -n kube-system
helm list -A
```

The controller can now call AWS APIs using its IAM role.

---

# Step 9: Configure TLS with ACM

TLS encrypts communication between clients and the server. HTTPS is configured by attaching an ACM certificate to the Application Load Balancer.

This implementation used a **self-signed certificate** for `wisecow.local`, generated with OpenSSL:

```text
tls/tls.crt
tls/tls.key
```

Import it into ACM:

```powershell
aws acm import-certificate `
  --certificate fileb://tls/tls.crt `
  --private-key fileb://tls/tls.key `
  --region ap-south-1
```

The command returns a **certificate ARN**. You use it in the Ingress in the next step.

### Note on the self-signed certificate

The certificate is not issued by a publicly trusted authority, and it is for `wisecow.local` while the application is reached through the ALB hostname. A browser can therefore show a certificate warning. The connection is still encrypted, but the certificate is not trusted. Using `curl -k` skips certificate validation, so it confirms the HTTPS endpoint responds but does not prove the certificate is trusted.

### Production TLS

1. Register or use a domain you control.
2. Request a publicly trusted ACM certificate and complete domain validation.
3. Point DNS at the ALB.
4. Use the matching certificate ARN in the Ingress.
5. Verify HTTPS without disabling certificate validation.

---

# Step 10: Configure the Ingress and ALB

An Ingress defines rules for external HTTP and HTTPS traffic entering Kubernetes. The AWS Load Balancer Controller watches it and builds the Application Load Balancer.

### `ingress.yml`

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress

metadata:
  name: wisecow-ingress
  namespace: default

  annotations:
    alb.ingress.kubernetes.io/scheme: internet-facing
    alb.ingress.kubernetes.io/target-type: ip
    alb.ingress.kubernetes.io/listen-ports: '[{"HTTP":80},{"HTTPS":443}]'
    alb.ingress.kubernetes.io/ssl-redirect: '443'
    alb.ingress.kubernetes.io/certificate-arn: YOUR_ACM_CERTIFICATE_ARN

spec:
  ingressClassName: alb

  rules:
  - http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: wisecow
            port:
              number: 4499
```

Replace `YOUR_ACM_CERTIFICATE_ARN` with the ARN from Step 9.

| Annotation | Purpose |
|---|---|
| `scheme: internet-facing` | Requests an internet-facing ALB |
| `target-type: ip` | Registers Pod IP addresses as ALB targets |
| `listen-ports` | Creates HTTP and HTTPS listeners |
| `ssl-redirect` | Redirects HTTP to HTTPS |
| `certificate-arn` | Associates the ACM certificate with the ALB |

### Why IP target mode?

```text
ALB -> Pod IP -> Container
```

The ALB registers Pod IP addresses directly. With instance target mode, traffic would go through worker nodes and a NodePort instead.

```powershell
kubectl apply -f ingress.yml
kubectl get ingress
kubectl describe ingress wisecow-ingress
```

The ALB hostname appears in the Ingress address once provisioning completes, which can take several minutes.

---

# Step 11: Verify the manual deployment

Before automating, prove that the platform works end to end.

```powershell
kubectl get pods
kubectl get services
kubectl get ingress
curl.exe -k -I https://YOUR_ALB_HOSTNAME
```

Expected: the Pod is `Running`, the Ingress shows the ALB hostname, and the HTTPS request returns:

```text
HTTP/1.1 200
```

Open the ALB hostname in a browser to see Wisecow. With the self-signed certificate the browser may show a warning, which is an expected limitation of this implementation.

---

# Step 12: Push the project to GitHub

The workflow lives in the repository, and the pipeline's AWS trust is tied to the repository and branch, so the project must be on GitHub before the IAM setup.

```powershell
git init
git branch -M main
git remote add origin https://github.com/YOUR_USERNAME/YOUR_REPOSITORY.git
git remote -v

git add .
git commit -m "Initial Wisecow DevOps project"
git push -u origin main
```

Make sure that:

- The Dockerfile, Kubernetes manifests and workflow are committed.
- The TLS private key (`tls/tls.key`) is **not** committed.

---

# Step 13: IAM for GitHub Actions (OIDC)

### Why

GitHub Actions needs AWS access to authenticate, push Docker images to ECR and deploy to EKS. Instead of storing permanent AWS access keys in GitHub Secrets, we use **OpenID Connect (OIDC)**: GitHub issues a short-lived identity token, AWS STS checks it against the role's trust policy, and the workflow receives **temporary credentials**.

```text
GitHub Actions -> GitHub OIDC token -> AWS STS -> assume IAM role -> temporary credentials -> AWS resources
```

### 13.1 Create the GitHub OIDC identity provider

In AWS IAM, add an OpenID Connect provider:

| Setting | Value |
|---|---|
| Provider URL | `https://token.actions.githubusercontent.com` |
| Audience | `sts.amazonaws.com` |

This establishes trust between AWS IAM and GitHub Actions.

### 13.2 Create the IAM role `GitHubActions-Wisecow-Deploy`

The trust policy lets GitHub's OIDC provider assume the role, restricted to the specific repository and branch:

```json
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": {
      "Federated": "arn:aws:iam::<ACCOUNT_ID>:oidc-provider/token.actions.githubusercontent.com"
    },
    "Action": "sts:AssumeRoleWithWebIdentity",
    "Condition": {
      "StringEquals": {
        "token.actions.githubusercontent.com:aud": "sts.amazonaws.com",
        "token.actions.githubusercontent.com:sub": "<SUBJECT_FROM_YOUR_TOKEN>"
      }
    }
  }]
}
```

| Element | Meaning |
|---|---|
| Federated principal | The GitHub OIDC provider |
| `sts:AssumeRoleWithWebIdentity` | Exchange the GitHub token for temporary credentials |
| `aud` | The token must be intended for AWS STS |
| `sub` | Restricts the role to the intended repository and branch, so other repositories cannot assume it |

The `sub` value must match the claims in the real token. In this project the token carried immutable owner and repository identifiers:

```text
repo:ompatel54@343619876/project-wisecow@1487007112:ref:refs/heads/main
```

That value is specific to this repository identity. Inspect the actual claims before reusing it in another environment, and restrict the role to the intended repository and `main` branch.

```powershell
aws iam create-role --role-name GitHubActions-Wisecow-Deploy --assume-role-policy-document file://github-trust-policy.json
```

### 13.3 Configure ECR permissions

The role needs permission to push images to the ECR repository. Attach a permissions policy:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": "ecr:GetAuthorizationToken",
      "Resource": "*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "ecr:BatchCheckLayerAvailability",
        "ecr:InitiateLayerUpload",
        "ecr:UploadLayerPart",
        "ecr:CompleteLayerUpload",
        "ecr:PutImage",
        "ecr:BatchGetImage"
      ],
      "Resource": "arn:aws:ecr:ap-south-1:<ACCOUNT_ID>:repository/wisecow-ecr"
    },
    {
      "Effect": "Allow",
      "Action": "eks:DescribeCluster",
      "Resource": "arn:aws:eks:ap-south-1:<ACCOUNT_ID>:cluster/project-v1"
    }
  ]
}
```

| Statement | Purpose |
|---|---|
| `ecr:GetAuthorizationToken` | Lets Docker log in to ECR (this action is account-wide, so its resource is `*`) |
| ECR upload actions, `PutImage` and `BatchGetImage` | Upload layers, publish the image and read its manifest; scoped to the `wisecow-ecr` repository |
| `eks:DescribeCluster` | Lets `aws eks update-kubeconfig` read the cluster details |

```powershell
aws iam put-role-policy --role-name GitHubActions-Wisecow-Deploy --policy-name WisecowDeployPermissions --policy-document file://github-permissions.json
```

### 13.4 Give the role access to EKS

AWS IAM permissions do not automatically allow an IAM role to deploy Kubernetes resources. IAM controls which AWS APIs an identity can call; **EKS access entries** map an IAM identity to Kubernetes permissions.

We created an EKS access entry for `GitHubActions-Wisecow-Deploy`:

| Setting | Value |
|---|---|
| Principal | `GitHubActions-Wisecow-Deploy` |
| Type | `STANDARD` |
| Access policy | `AmazonEKSEditPolicy` |
| Scope | Namespace `default` |

```powershell
aws eks create-access-entry `
  --cluster-name project-v1 --region ap-south-1 `
  --principal-arn arn:aws:iam::<ACCOUNT_ID>:role/GitHubActions-Wisecow-Deploy `
  --type STANDARD

aws eks associate-access-policy `
  --cluster-name project-v1 --region ap-south-1 `
  --principal-arn arn:aws:iam::<ACCOUNT_ID>:role/GitHubActions-Wisecow-Deploy `
  --policy-arn arn:aws:eks::aws:cluster-access-policy/AmazonEKSEditPolicy `
  --access-scope type=namespace,namespaces=default
```

The cluster's authentication mode must support EKS access entries. This lets the workflow modify the Kubernetes resources in the application's namespace, and nothing cluster-wide.

### 13.5 Configure the GitHub repository variable

In the repository: **Settings, Secrets and variables, Actions, Variables**.

| Variable | Value |
|---|---|
| `AWS_ACCOUNT_ID` | Your 12-digit AWS account ID |

The workflow uses it to build the role ARN. No permanent AWS access keys are stored in GitHub.

---

# Step 14: The GitHub Actions workflow

The workflow `.github/workflows/deploy.yml` runs on every push to `main`.

### Pipeline stages

```text
Developer push
   -> Checkout source code
   -> Authenticate with AWS (OIDC)
   -> Login to ECR
   -> Build Docker image
   -> Push image to ECR
   -> Configure kubectl for EKS
   -> Update the image in deployment.yml
   -> Apply Deployment, Service and Ingress
   -> Verify the rollout
```

### `deploy.yml`

```yaml
name: Wisecow CI/CD Pipeline

on:
  push:
    branches:
      - main

permissions:
  id-token: write
  contents: read

env:
  AWS_REGION: ap-south-1
  ECR_REPOSITORY: wisecow-ecr
  EKS_CLUSTER_NAME: project-v1
  DEPLOYMENT_NAME: wisecow
  CONTAINER_NAME: wisecow

jobs:
  build-and-deploy:
    name: Build, Push and Deploy
    runs-on: ubuntu-latest

    steps:
      - name: Checkout source code
        uses: actions/checkout@v4

      - name: Configure AWS credentials using OIDC
        uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: arn:aws:iam::${{ vars.AWS_ACCOUNT_ID }}:role/GitHubActions-Wisecow-Deploy
          aws-region: ${{ env.AWS_REGION }}

      - name: Login to Amazon ECR
        id: login-ecr
        uses: aws-actions/amazon-ecr-login@v2

      - name: Build and push Docker image
        id: build-image
        env:
          REGISTRY: ${{ steps.login-ecr.outputs.registry }}
          IMAGE_TAG: ${{ github.sha }}
        run: |
          docker build -t $REGISTRY/$ECR_REPOSITORY:$IMAGE_TAG .
          docker push $REGISTRY/$ECR_REPOSITORY:$IMAGE_TAG

      - name: Configure kubectl for EKS
        run: |
          aws eks update-kubeconfig \
            --region $AWS_REGION \
            --name $EKS_CLUSTER_NAME

      - name: Deploy Kubernetes resources
        env:
          IMAGE_URI: ${{ steps.login-ecr.outputs.registry }}/${{ env.ECR_REPOSITORY }}:${{ github.sha }}
        run: |
          sed -i "s|\(^[[:space:]]*image: *\).*|\1$IMAGE_URI|" deployment.yml
          kubectl apply -f deployment.yml
          kubectl apply -f service.yml
          kubectl apply -f ingress.yml
          kubectl rollout status deployment/wisecow \
            -n default --timeout=180s
```

Verify this file in the repository before copying it, and keep it consistent with your current AWS resources.

### What each part does

| Part | Purpose |
|---|---|
| `on: push: branches: main` | Runs the workflow after a push to `main` |
| `permissions: id-token: write` | Allows GitHub Actions to request an OIDC identity token |
| `permissions: contents: read` | Allows checkout of the repository |
| `runs-on: ubuntu-latest` | GitHub provides an Ubuntu runner; every command runs there, not on your computer |
| `actions/checkout@v4` | Downloads the repository onto the runner |
| `configure-aws-credentials@v4` | Exchanges the OIDC token for temporary credentials by assuming the IAM role |
| `amazon-ecr-login@v2` | Authenticates Docker with ECR |
| `docker build` and `docker push` | Build the image and push it to ECR |
| `IMAGE_TAG: ${{ github.sha }}` | Uses the Git commit SHA as the tag, so every image is traceable to a commit |
| `aws eks update-kubeconfig` | Configures kubectl access to the EKS cluster on the runner |
| `sed -i ...` | Replaces the image URI in `deployment.yml` with the new image (on the runner, not on your computer) |
| `kubectl apply -f ...` | Creates or updates the Deployment, Service and Ingress |
| `kubectl rollout status` | Waits for the rollout to complete and fails the run if it does not |

Pushing an image to ECR does not update an existing Deployment, which is why the workflow also updates the manifest and applies it.

---

# Step 15: Test the complete pipeline

### 1. Modify the application

Make a small change to `wisecow.sh`.

### 2. Commit and push

```powershell
git add .
git commit -m "Test automated deployment"
git push origin main
```

### 3. Check GitHub Actions

Open **GitHub Repository, Actions**, then the latest run. Confirm these steps succeed: checkout, configure AWS credentials, login to ECR, build and push the image, configure kubectl, deploy the Kubernetes resources, and verify the rollout.

### 4. Verify ECR

A new image tagged with the Git commit SHA should exist:

```powershell
aws ecr list-images --repository-name wisecow-ecr --region ap-south-1
```

### 5. Verify EKS

```powershell
kubectl get pods
kubectl get deployments
kubectl get services
kubectl get ingress
kubectl rollout status deployment/wisecow
```

### 6. Verify the application

Open the ALB hostname in a browser and confirm the updated Wisecow application is displayed. With the self-signed certificate the browser may show a warning, which is an expected limitation of this implementation.

---

# IAM permission flow summary

This project uses two separate IAM roles:

| Role | Used by | Purpose |
|---|---|---|
| `AmazonEKSLoadBalancerControllerRole` | AWS Load Balancer Controller (a Pod) | Manage ALBs and related AWS resources |
| `GitHubActions-Wisecow-Deploy` | GitHub Actions (a workflow) | Authenticate to AWS, push images to ECR, deploy to EKS |

### AWS Load Balancer Controller

```text
EKS OIDC Provider
       |
       v
IAM Trust Policy
       |
       v
AmazonEKSLoadBalancerControllerRole  <-- AWSLoadBalancerControllerIAMPolicy
       |
       v
Kubernetes ServiceAccount (annotated with the role ARN)
       |
       v
AWS Load Balancer Controller
       |
       v
Creates and manages the AWS ALB
```

### GitHub Actions

```text
GitHub Repository
       |
       v
GitHub Actions Workflow
       |
       v
GitHub OIDC Provider
       |
       v
AWS IAM Trust Policy
       |
       v
GitHubActions-Wisecow-Deploy
       |
       +--------------------+
       |                    |
       v                    v
 ECR Permissions      EKS Access Entry
       |                    |
       v                    v
 Push Docker Image    Deploy Kubernetes Resources
```

### IRSA compared with GitHub OIDC

| | IRSA | GitHub OIDC |
|---|---|---|
| Identity source | Kubernetes Service Account, through the EKS OIDC provider | GitHub Actions run |
| Who gets AWS access | A Pod | A workflow |
| Used here for | AWS Load Balancer Controller | CI/CD pipeline |
| Result | Temporary AWS credentials | Temporary AWS credentials |

### Key learning

IAM authentication and Kubernetes authorization are separate concepts.

- IAM controls which AWS APIs an identity can access.
- EKS access entries map an IAM identity to Kubernetes access permissions.
- IRSA gives a Kubernetes Service Account an IAM identity.
- OIDC lets an external identity provider, such as GitHub, authenticate without permanent AWS access keys.
- A trust policy says **who** may assume a role; a permissions policy says **what** the role may do.

---

# Useful commands

### Docker

```powershell
docker build -t wisecow-local:test .
docker images
docker ps
docker logs CONTAINER_NAME
docker stop CONTAINER_NAME
docker rm CONTAINER_NAME
```

### AWS

```powershell
aws sts get-caller-identity
aws eks list-clusters --region ap-south-1
aws eks describe-cluster --name project-v1 --region ap-south-1
aws ecr list-images --repository-name wisecow-ecr --region ap-south-1
aws ec2 describe-vpcs --region ap-south-1
aws ec2 describe-subnets --region ap-south-1
```

### Kubernetes

```powershell
kubectl get nodes
kubectl get pods -A
kubectl get deployments
kubectl get services
kubectl get ingress
kubectl describe deployment wisecow
kubectl describe ingress wisecow-ingress
kubectl logs deployment/wisecow
kubectl get events --sort-by=.metadata.creationTimestamp
kubectl rollout status deployment/wisecow
```

### Helm

```powershell
helm version
helm repo list
helm repo update
helm list -A
helm get values aws-load-balancer-controller -n kube-system
helm history aws-load-balancer-controller -n kube-system
```

### Git

```powershell
git status
git add .
git commit -m "Update application"
git push origin main
git pull origin main
git remote -v
git log --oneline
```

---

# Security considerations

- **AWS credentials:** do not store permanent AWS access keys in the repository or GitHub Secrets. Use GitHub OIDC and an IAM role with restricted permissions.
- **IAM permissions:** follow least privilege for the AWS Load Balancer Controller, GitHub Actions and Kubernetes workloads. Do not attach unrestricted administrator permissions.
- **TLS private key:** never commit `tls.key`.
- **GitHub workflow:** allow only the intended repository and branch to assume the deployment role. For stronger supply-chain security, consider pinning third-party GitHub Actions to verified commit SHAs.
- **EKS access:** give CI/CD identities only the Kubernetes permissions the application needs, and avoid broad cluster-wide access.

---

# Improvements for production readiness

These are suggested future improvements, not features already implemented.

| Improvement | Benefit |
|---|---|
| Publicly trusted TLS certificate | Removes browser certificate warnings |
| Custom domain | Stable application address |
| Multiple replicas | Better availability |
| Readiness probes | Keeps traffic away from unready Pods |
| Liveness probes | Helps recover unhealthy containers |
| Resource requests and limits | Controls CPU and memory allocation |
| Automatic rollback | Recovers from unsuccessful deployments |
| CloudWatch monitoring | AWS infrastructure monitoring |
| Centralized logging | Easier troubleshooting |
| Terraform or CloudFormation | Reproducible infrastructure |
| Image vulnerability scanning | Detects vulnerable dependencies |
| GitHub environment approvals | Controlled production deployments |
| Image retention policies | Controls ECR storage usage |

---

# Final project results

| Requirement | Result |
|---|---|
| Wisecow containerization and Docker image build | Completed |
| Amazon ECR integration | Completed |
| Amazon EKS deployment | Completed |
| Kubernetes Deployment, Service and Ingress | Completed |
| AWS Load Balancer Controller | Installed |
| Application Load Balancer | Provisioned |
| ACM certificate integration | Completed (imported self-signed certificate) |
| HTTPS endpoint response | Verified |
| GitHub Actions workflow | Completed |
| GitHub OIDC authentication | Configured |
| ECR image publishing | Automated |
| EKS access for CI/CD | Configured |
| Automatic Kubernetes deployment | Completed |
| Deployment rollout verification | Configured |

The pipeline was tested by modifying the application, committing and pushing to `main`. It retrieved the latest source, authenticated with AWS through OIDC, built and pushed a new Docker image to Amazon ECR, configured access to Amazon EKS, updated the Deployment manifest, applied the Deployment, Service and Ingress, and verified the rollout. The updated application was then reachable through the AWS Application Load Balancer.

---

# Conclusion

This project demonstrates an end-to-end DevOps workflow on AWS and Kubernetes. It combines containerization, cloud infrastructure, Kubernetes orchestration, AWS networking, identity management, load balancing, TLS configuration and CI/CD automation.

Key learning outcomes:

- How Docker packages an application and how Amazon ECR stores images.
- How Amazon EKS runs Kubernetes workloads, and how Deployments, Services and Ingress fit together.
- How the AWS Load Balancer Controller and Helm provision an Application Load Balancer.
- How IAM, OIDC and IRSA provide temporary AWS credentials without stored keys.
- The difference between AWS authentication and Kubernetes authorization.
- How GitHub Actions automates image publishing and Kubernetes deployment.

**The goal was not just to deploy an application, but to create an automated deployment workflow that can be understood, reproduced and extended.**

---

# References

- Wisecow application: https://github.com/nyrahul/wisecow
- Project repository: https://github.com/ompatel54/project-wisecow
- AWS EKS documentation: https://docs.aws.amazon.com/eks/
- Amazon ECR documentation: https://docs.aws.amazon.com/ecr/
- AWS Load Balancer Controller: https://docs.aws.amazon.com/eks/latest/userguide/aws-load-balancer-controller.html
- Kubernetes documentation: https://kubernetes.io/docs/
- Helm documentation: https://helm.sh/docs/
- GitHub Actions documentation: https://docs.github.com/en/actions
- GitHub OIDC with AWS: https://docs.github.com/en/actions/how-tos/secure-your-work/security-harden-deployments/oidc-in-aws
- AWS Certificate Manager: https://docs.aws.amazon.com/acm/

---

**Project repository:** https://github.com/ompatel54/project-wisecow

**Technologies:** AWS | Docker | Kubernetes | Amazon EKS | Amazon ECR | GitHub Actions | Helm | IAM | OIDC | ALB | TLS
