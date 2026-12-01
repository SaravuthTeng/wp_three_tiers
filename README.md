# Three-Tier WordPress Architecture on AWS ECS Fargate (Terraform)

A highly available, three-tier WordPress application deployed on AWS using **Terraform**. This project runs serverless **WordPress** containers on **AWS ECS Fargate** in private subnets, backed by **Amazon EFS** for persistent `wp-content` storage, an isolated **Amazon RDS MySQL** database, and an **Application Load Balancer (ALB)** with automated **SSL/TLS** via **AWS Certificate Manager (ACM)** and **Route 53**.

---

## Architecture Overview

```text
                        [ Internet / Users ]
                                 │
                          HTTPS (Port 443)
                       Route 53 + ACM SSL/TLS
                                 ▼
┌─────────────────────────────────────────────────────────────────┐
│ VPC (Multi-AZ: ap-southeast-2a & ap-southeast-2b)               │
│                                                                 │
│  ┌───────────────────────────────────────────────────────────┐  │
│  │ Tier 1: Public Subnets                                    │  │
│  │  • Application Load Balancer (HTTP -> HTTPS Redirect)     │  │
│  │  • NAT Gateway + Elastic IP (Outbound Internet for Tasks) │  │
│  └─────────────────────────────┬─────────────────────────────┘  │
│                                │ Port 80 (Internal)             │
│  ┌─────────────────────────────▼─────────────────────────────┐  │
│  │ Tier 2: Private Application Subnets                       │  │
│  │  • ECS Fargate Service (wordpress:latest)                 │  │
│  │  • Amazon EFS Mount Target (/var/www/html/wp-content)     │  │
│  │  • CloudWatch Logs (/ecs/dev-wordpress)                   │  │
│  └─────────────────────────────┬─────────────────────────────┘  │
│                                │ Port 3306 (MySQL)              │
│  ┌─────────────────────────────▼─────────────────────────────┐  │
│  │ Tier 3: Isolated Database Subnets (No Internet / No NAT)  │  │
│  │  • Amazon RDS MySQL 8.0 (db.t3.micro, 20GB gp3)           │  │
│  └───────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────┘
```

### Key Architectural Highlights
* **Three-Tier Network Isolation (`network.tf`):** Separates public, private, and isolated database subnets across two Availability Zones (`ap-southeast-2a` and `ap-southeast-2b`). The database tier has zero routes to an Internet Gateway or NAT Gateway.
* **Least-Privilege Security Groups:** Chained security group rules (`public_sg` -> `private_sg` -> `isolate_sg` & `efs_sg`) ensure each tier only accepts traffic from the layer directly above it.
* **Serverless Containers + Persistent Storage (`ecs.tf`, `efs.tf`):** ECS Fargate runs `wordpress:latest` without managing EC2 servers, while encrypted Amazon EFS persists `/var/www/html/wp-content` (uploads, themes, and plugins) across container restarts.
* **Isolated Relational Database (`db.tf`):** Managed Amazon RDS MySQL 8.0 (`db.t3.micro`) deployed inside a Multi-AZ DB subnet group.
* **Custom Domain & Automated HTTPS (`abl.tf`, `route53.tf`):** Route 53 manages DNS records and automatically validates a wildcard ACM SSL certificate (`*.tengdevops.shop`), enforcing HTTP-to-HTTPS (`301`) redirection at the ALB.

---

## Repository Structure

```text
.
├── abl.tf                 # Application Load Balancer, Target Group, HTTP/HTTPS Listeners
├── backend.tf             # Remote Terraform state configuration
├── db.tf                  # Isolated Amazon RDS MySQL 8.0 instance & DB Subnet Group
├── ecs.tf                 # ECS Cluster, Fargate Task Definition, Service & CloudWatch Logs
├── efs.tf                 # Encrypted Amazon EFS file system & mount targets
├── iam.tf                 # ECS Task Execution IAM Role & policy attachments
├── main.tf                # Core Terraform configuration
├── network.tf             # VPC, IGW, Public/Private/Isolated Subnets, NAT GW, Route Tables, SGs
├── output.tf              # Terraform outputs (HTTPS URL, VPC/Subnet/SG IDs, Nameservers)
├── provider.tf            # AWS provider configuration
├── route53.tf             # Route 53 Hosted Zone, DNS Alias records & ACM SSL validation
├── variable.tf            # Input variable declarations
├── version.tf             # Terraform & AWS provider version constraints
└── tfvars.example.txt     # Example variable values template
```

---

## Quick Start Deployment

### 1. Clone & Configure Variables
```bash
git clone https://github.com<your-username>/aws-tf-three-tier-project.git
cd aws-tf-three-tier-project
cp tfvars.example.txt terraform.tfvars
```
Update `terraform.tfvars` with your AWS region, CIDR block, database credentials, and domain name.

### 2. Initialize, Validate & Plan
```bash
terraform init
terraform validate
terraform plan
```

### 3. Deploy to AWS
```bash
terraform apply
```
* **Domain Delegation:** Copy the 4 AWS nameservers from the `namecheap_nameservers` output and add them under **Custom DNS** in your domain registrar.
* **Verify Live Site:** Once `Apply complete!` finishes and Fargate passes ALB health checks (~2–3 minutes), open `https://<your-domain>` to complete the WordPress setup wizard.

---

## Cost Management & Cleanup

To avoid ongoing hourly AWS charges when not testing:

```bash
# Destroy all compute, database, and networking resources
terraform destroy
```

*(Tip: To keep your Route 53 Hosted Zone and validated ACM certificate intact between test sessions while dropping hourly costs to `$0.00/hr`, destroy only the billable compute, storage, database, and VPC resources using `-target` flags.)*
