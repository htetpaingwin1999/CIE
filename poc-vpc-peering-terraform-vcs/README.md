# AWS VPC Peering Lab

A Terraform learning project for deploying frontend and backend infrastructure on AWS and practicing connectivity between VPCs.

## Overview

- **AWS Region:** Singapore (`ap-southeast-1`)
- **Infrastructure:** VPCs, subnets, routing, security groups, and EC2 instances
- **Structure:** Six Terraform configurations, each managed in a separate HCP Terraform workspace
- **Workflow:** Previously tested using the CLI-driven workflow; now being configured for GitHub VCS integration
- **AWS Authentication:** IAM Role with OIDC is planned to replace static access keys

## Project Structure

| Directory | Purpose |
|---|---|
| `frontend-network` | Frontend VPC, subnets, and networking |
| `backend-network` | Backend VPC, subnets, and networking |
| `frontend-security` | Frontend security groups and rules |
| `backend-security` | Backend security groups and rules |
| `frontend-compute` | Frontend EC2 instances and related resources |
| `backend-compute` | Backend EC2 instances and related resources |

VPC peering is managed within the existing configurations rather than a separate workspace.

## VCS Workflow

1. Push Terraform code to GitHub.
2. Connect each HCP Terraform workspace to the repository.
3. Set each workspace's working directory to its corresponding project directory.
4. Configure AWS authentication and required variables.
5. Review the Terraform plan and manually approve the apply.

Update organization names and workspace references in the code to match your HCP Terraform setup.

## Cleanup

Destroy compute resources first, followed by security and networking resources, following dependencies between workspaces.

Do not commit Terraform state, credentials, variable files containing secrets, or SSH private keys.