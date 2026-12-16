# Deploy shared AWS endpoints across Singapore, Tokyo, and Ireland

Build one Ubuntu image in each Region with Packer. Then run Terraform once to deploy all three Regions. Each Region has one hub VPC and two spoke VPCs. The six private EC2 instances use their regional Systems Manager endpoints and share one S3 interface endpoint in Singapore.

![Endpoint sharing architecture](assets/architecture.png)

| Region | Account | Hub CIDR | Spoke 1 | Spoke 2 | S3 endpoint |
|---|---|---|---|---|---|
| Singapore | A | 10.10.0.0/16 | 10.11.1.10 | 10.12.1.10 | Singapore |
| Tokyo | A | 10.20.0.0/16 | 10.21.1.10 | 10.22.1.10 | Singapore |
| Ireland | B | 10.30.0.0/16 | 10.31.1.10 | 10.32.1.10 | Singapore |

| AWS account | Region | CLI profile | Packer owner tag prefix |
|---|---|---|---|
| A | Singapore · ap-southeast-1 | free-master-user | hub-spoke-demo |
| A | Tokyo · ap-northeast-1 | free-master-user | htetpaingwin |
| B | Ireland · eu-west-1 | frontend-dev | hub-spoke-demo |

**Cost warning.** The lab uses six EC2 instances and ten interface endpoints across three Availability Zones per Region. Charges can continue while the lab is idle. Follow step 7 when you finish.

## 1. Prepare your workstation and AWS accounts

Use two AWS accounts. Account A owns Singapore and Tokyo. Account B owns Ireland. In both accounts, use an identity with permissions to build EC2 images and manage the lab's VPCs, peering, endpoints, Route 53 private zones, EC2 instances, IAM roles and instance profiles. The identities also need permission to pass the EC2 roles and start SSM sessions.

Install AWS CLI v2, the Session Manager plugin, Packer and Terraform 1.9 or later. Open a terminal in the project root, `endpoint-sharing`, and check the tools.

```bash
aws --version
session-manager-plugin --version
packer version
terraform version
ls 01-ami modules multi-region-network
```

## 2. Configure and verify the AWS profiles

For access-key profiles, run these commands and enter the credentials at the prompts. Use `ap-southeast-1` as the default Region for Account A and `eu-west-1` for Account B. Choose `json` for the output format. Keep credentials out of Terraform files.

```bash
aws configure --profile free-master-user
aws configure --profile frontend-dev
```

If you use IAM Identity Center, configure the same profile names with `aws configure sso --profile PROFILE_NAME` instead. Verify that the two commands below return **different account IDs**.

```bash
aws sts get-caller-identity --profile free-master-user
aws sts get-caller-identity --profile frontend-dev
```

## 3. Build the three custom AMIs

Packer launches a temporary Ubuntu 24.04 instance, connects over SSH, removes the preinstalled SSM Agent and saves a private AMI. The template relies on a default VPC and a subnet where the builder is reachable over SSH in each Region. Check these before building. The private lab subnets are created later.

From the project root, initialize Packer and build each image once. Keep the owner values below because Terraform looks up each AMI by its Name tag.

```bash
cd 01-ami
packer init .
packer validate .

# Singapore
packer build -var aws_profile=free-master-user -var aws_region=ap-southeast-1 -var owner=hub-spoke-demo .

# Tokyo
packer build -var aws_profile=free-master-user -var aws_region=ap-northeast-1 -var owner=htetpaingwin .

# Ireland
packer build -var aws_profile=frontend-dev -var aws_region=eu-west-1 -var owner=hub-spoke-demo .
```

Record the AMI ID from each successful build. Before continuing, confirm that all three images are available in their respective accounts and Regions. If one build fails, retry only that Region.

## 4. Configure and deploy Terraform

From `01-ami`, switch to the Terraform root.

```bash
cd ../multi-region-network
```

Create or edit `terraform.tfvars` in this directory.

```hcl
hub_profile        = "free-master-user"
ireland_profile    = "frontend-dev"
instance_type      = "t3.micro"
enable_ec2messages = true
```

Initialize the providers, validate the configuration, run the mock tests and review the deployment plan.

```bash
terraform init
terraform validate
terraform test
terraform plan -out=lab.tfplan
```

For a fresh deployment, expect nine VPCs, six EC2 instances, ten interface endpoints and three private hosted zones. Check the account IDs and AMIs in the planned outputs. Investigate any unexpected deletions before applying. Keep the plan and state files private.

```bash
terraform apply lab.tfplan
terraform output account_ids
terraform output custom_amis
terraform output endpoint_vpc_ids
terraform output private_zone_ids
terraform output session_manager_commands
```

### How Terraform builds the network

Terraform manages dependencies and can create independent resources in parallel. Run the root configuration once. The modules do not need separate applies.

1. **Regional networks.** Each Region gets a hub, two spokes, private subnets, route tables and a shared EC2 instance profile for its two spokes.
2. **Regional connectivity.** Each spoke peers with its local hub. Routes and security groups allow HTTPS traffic to the endpoint interfaces.
3. **Service endpoints.** Each hub hosts SSM, SSMMessages and EC2Messages. Singapore also hosts S3. All interface endpoints use `private_dns_enabled = false`. VPC DNS support and DNS hostnames stay enabled.
4. **Private DNS.** Each regional Route 53 private hosted zone covers `<region>.amazonaws.com`. Alias A records point to the regional endpoints. Singapore also has `s3` and `*.s3` records.
5. **Shared S3 access.** The four Tokyo and Ireland spokes peer directly with the Singapore hub and associate with its private hosted zone. Account A authorizes the Ireland associations and Account B completes them.
6. **EC2 startup.** Each spoke launches one instance. Its startup script downloads the SSM Agent package through Singapore S3, installs it and starts the regional SSM connection.

## 5. Verify DNS and SSM from each spoke

### 5.1 Open an EC2 session from your workstation

In `multi-region-network`, list the login commands for the six instances.
Example

```bash
session_manager_commands = {
  "ireland-spoke1" = "aws ssm start-session --target i-0b9bddc8f8587109f --profile frontend-dev --region eu-west-1"
  "ireland-spoke2" = "aws ssm start-session --target i-054d33f7b033cd2aa --profile frontend-dev --region eu-west-1"
  "jp-spoke1" = "aws ssm start-session --target i-0d074ad2511e7e28d --profile free-master-user --region ap-northeast-1"
  "jp-spoke2" = "aws ssm start-session --target i-07664256b64be6f23 --profile free-master-user --region ap-northeast-1"
  "singapore-spoke1" = "aws ssm start-session --target i-0cd836c440dc04cba --profile free-master-user --region ap-southeast-1"
  "singapore-spoke2" = "aws ssm start-session --target i-0b8231d3acfabb2ac --profile free-master-user --region ap-southeast-1"
}
```
```bash
aws ssm start-session --target i-0b9bddc8f8587109f --profile frontend-dev --region eu-west-1
```

Copy one command and run it on your workstation. Expect `Starting session with SessionId: ...` followed by a shell prompt. **Run the remaining commands in section 5 inside the EC2 instance.** Repeat for both spokes in each Region. A laptop using ordinary public DNS cannot show what a spoke resolves.

If Session Manager returns `TargetNotConnected`, use **EC2 → Instances → Actions → Monitor and troubleshoot → Get system log**. Find `DNS TEST START` and `LAB SSM` to see the boot-time results without logging in. The error alone does not identify the cause.

### 5.2 Understand the three DNS scenarios

These are the three Singapore experiments that preceded the final deployment. They explain how the same service name can give different answers. The current Terraform configuration deploys the shared aliases directly. There is no scenario selector.

| Scenario | Endpoint private DNS | Custom private hosted zone (PHZ) | Expected answer in the hub | Expected answer in a spoke |
|---|---|---|---|---|
| 1. Public DNS | Off | None | Public IP | Public IP |
| 2. Zone without a matching record | Off | Regional PHZ associated with hub and spokes, no service aliases | NXDOMAIN | NXDOMAIN |
| 3. AWS-managed private DNS only | On | None | Endpoint private IPs | Public IP |

1. **Public DNS.** The resolver returns public addresses for the standard regional service name. This lab has no internet egress, so a successful DNS lookup still leaves the service unreachable.
2. **Missing record.** The resolver finds the associated regional PHZ but cannot find the requested name. It returns `NXDOMAIN` without retrying public DNS.
3. **Hub-only DNS.** AWS manages a private zone for the endpoint VPC. Peering provides IP connectivity, but it does not associate that zone with a spoke. The hub result is expected behavior. This lab provisions EC2 instances only in spokes.

In all three experiments, the spokes could not download the agent from Singapore S3 through the standard hostname. The custom AMI starts without the agent, so Session Manager cannot open a session until installation and registration succeed.

**What the deployed configuration changes.** Endpoint private DNS stays off. Each spoke uses an associated Route 53 PHZ with Alias A records that point to the hub interface endpoints. A matching alias returns the private IPs assigned to that endpoint's network interfaces (ENIs). AWS assigns these IPs when it creates the interfaces, so they can change after a rebuild.

### 5.3 Check regional service names inside EC2

Set `REGION` to the Region of the instance you logged into. Use `ap-southeast-1` for Singapore, `ap-northeast-1` for Tokyo or `eu-west-1` for Ireland. This example uses Ireland Spoke 1.

```bash
REGION=eu-west-1
hostname -I
for service in ssm ssmmessages ec2messages ec2; do
  nslookup "$service.$REGION.amazonaws.com"
done
dig "ssm.$REGION.amazonaws.com" A +noall +comments +answer
```

Expected output from Ireland Spoke 1, using example addresses from the lab

```text
10.31.1.10
;; ->>HEADER<<- opcode: QUERY, status: NOERROR
ssm.eu-west-1.amazonaws.com. 60 IN A 10.30.2.41
ssm.eu-west-1.amazonaws.com. 60 IN A 10.30.3.238
ssm.eu-west-1.amazonaws.com. 60 IN A 10.30.1.5
```

Read the answer addresses under the service name. The `Server` address, often `127.0.0.53`, identifies the local resolver. Check each service against its own ENIs in section 6. The order and TTL may vary.

| EC2 location | Expected IPs for each of ssm, ssmmessages and ec2messages | ec2 regional API |
|---|---|---|
| Singapore | Three addresses in 10.10.0.0/16 | NXDOMAIN |
| Tokyo | Three addresses in 10.20.0.0/16 | NXDOMAIN |
| Ireland | Three addresses in 10.30.0.0/16 | NXDOMAIN |

**Why each Region has its own SSM endpoints.** Spokes reach their regional hub's interface endpoints over VPC peering. Peering alone cannot turn a Singapore SSM endpoint into the Ireland or Tokyo service endpoint. The agent registers in its own Region and uses regional `ssm` and `ssmmessages` names. The lab also provides `ec2messages` for compatibility. The separate `ec2` API has no endpoint or alias here, so its name is absent from the matching PHZ.

### 5.4 Compare three S3 names inside EC2

Keep the same `REGION` value. The download script explicitly requests the Singapore service, so the remote spokes can share that endpoint over direct peering.

```bash
nslookup "s3.$REGION.amazonaws.com"
nslookup s3.ap-southeast-1.amazonaws.com
nslookup s3.amazonaws.com
dig s3.ap-southeast-1.amazonaws.com A +noall +comments +answer
```

| EC2 location | Local regional S3 | Singapore S3 | Global s3.amazonaws.com |
|---|---|---|---|
| Singapore | Singapore ENI IPs | Singapore ENI IPs | Public IPs |
| Tokyo | NXDOMAIN | Singapore ENI IPs | Public IPs |
| Ireland | NXDOMAIN | Singapore ENI IPs | Public IPs |

Tokyo and Ireland have no local S3 alias in their regional zones. The global name falls outside all three regional zones. A public answer does not establish internet access.

Example answers from Ireland

```text
** server can't find s3.eu-west-1.amazonaws.com: NXDOMAIN
s3.ap-southeast-1.amazonaws.com. 60 IN A 10.10.2.203
s3.ap-southeast-1.amazonaws.com. 60 IN A 10.10.3.217
s3.ap-southeast-1.amazonaws.com. 60 IN A 10.10.1.93
```

### 5.5 Verify actual connections inside EC2

```bash
sudo systemctl is-active amazon-ssm-agent
sudo ss -tnp state established '( dport = :443 )'
sudo grep -E 'Connecting to|200 OK|LAB SSM' /var/log/user-data.log
```

Expect `active`. During a session, compare the SSM worker's peer IP on port 443 with the regional SSMMessages ENIs. The completed S3 download usually no longer appears in `ss`. Use the startup log to confirm which IP accepted the download.

Example from Ireland Spoke 1

```text
Connecting to s3.ap-southeast-1.amazonaws.com (s3.ap-southeast-1.amazonaws.com)|10.10.2.203|:443... connected.
HTTP request sent, awaiting response... 200 OK
LAB SSM TC-05 ireland-spoke1 Singapore S3 download succeeded
LAB SSM TC-05 ireland-spoke1 agent started
```

Type `exit` to return to your workstation.

## 6. Remove the lab

Save the evidence you need. From `multi-region-network` on your workstation, use the same Terraform state and AWS profiles. Review the destruction plan before confirming.

```bash
terraform plan -destroy
terraform destroy
terraform state list
```

After successful cleanup, the state list should be empty. Packer images and their EBS snapshots remain outside Terraform. If you no longer need them, use the recorded AMI IDs to deregister each lab image in its original account and Region. Delete only the associated snapshots that are no longer in use.
