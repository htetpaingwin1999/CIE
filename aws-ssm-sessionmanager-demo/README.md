## Install the AWS Session Manager Plugin

The Session Manager plugin lets the AWS CLI open interactive sessions to EC2 instances through AWS Systems Manager.

### macOS

**1. Install the plugin with Homebrew**

```bash
brew install --cask session-manager-plugin
```

**2. Verify the installation**

```bash
session-manager-plugin
```

**3. Check the installed version**

```bash
session-manager-plugin --version
```

### Windows

**1. Install the plugin**

Download and run the [AWS Session Manager Plugin installer](https://s3.amazonaws.com/session-manager-downloads/plugin/latest/windows/SessionManagerPluginSetup.exe). Approve the administrator prompt and follow the setup instructions.

**2. Verify the installation**

Open a new PowerShell window and run:

```powershell
session-manager-plugin
```

**3. Check the installed version**

```powershell
session-manager-plugin --version
```

### Expected verification output

The `session-manager-plugin` command displays this message on both platforms:

```text
The Session Manager plugin is installed successfully.
Use the AWS CLI to start a session.
```

## Deploy the Demo with Terraform

**1. Clone the repository**

Replace `REPOSITORY_URL` with the Git clone URL, then open the folder containing `providers.tf`.

```bash
git clone "REPOSITORY_URL"
cd "PATH_TO_TERRAFORM_DIRECTORY"
```

**2. Configure AWS credentials**

```bash
aws configure
```

Enter the AWS access key ID, secret access key, default Region, and output format when prompted. Confirm the active AWS identity before deploying:

```bash
aws sts get-caller-identity
```

**3. Update `providers.tf`**

Set the AWS Region for the deployment. If the provider specifies a `profile`, set it to the configured AWS CLI profile name. Keep access keys in the AWS CLI configuration.

**4. Initialize Terraform and apply the configuration**

```bash
terraform init
terraform plan
terraform apply
```

Review the changes shown by `terraform apply`, then enter `yes` to confirm.

**5. Check the Terraform output**

After `terraform apply` completes, run:

```bash
terraform output
```

Copy the EC2 instance ID for `instance01`. The ID is used to start the Session Manager session in the next step.

![Terraform output showing the EC2 instance ID](./images/output.png)

### Connect to `instance01` with Session Manager

**6. Configure a named AWS CLI profile**

```bash
aws configure --profile ssm-demo
```

Enter the AWS credentials and set the default Region to the Region where the EC2 instance was deployed. If a named profile is already configured, use its name in place of `ssm-demo`.

**7. Start the session**

Use the EC2 instance ID from `terraform output`.

```bash
aws ssm start-session --target i-067ffd321009afe3d --profile free-master-user
```

A successful connection opens an interactive shell on `instance01`. Run `exit` to close the session.

![Session Manager shell connected to instance01](./images/session-instance01.png)

### Check the SSM Agent on `instance01`

Run these commands inside the Ubuntu shell opened through Session Manager. The service name below applies to an SSM Agent installed through Snap.

**8. Check the installed agent version**

```bash
snap list amazon-ssm-agent
```

**9. Check the running agent process**

```bash
pgrep -af amazon-ssm-agent
```

![SSM Agent package and process checks on instance01](./images/check-ssm-agent.png)

**10. Check the agent service status**

```bash
sudo systemctl status snap.amazon-ssm-agent.amazon-ssm-agent.service --no-pager
```

`active (running)` means the SSM Agent service is running.

![SSM Agent service showing active status on instance01](./images/instance01-active-status.png)

### Test Session Manager with the SSM Agent stopped

**11. Stop the SSM Agent and confirm the service status**

Run these commands on `instance01` through another configured access method, such as the EC2 Serial Console. Stopping the agent can disconnect the current Session Manager shell.

```bash
sudo systemctl stop snap.amazon-ssm-agent.amazon-ssm-agent.service
sudo systemctl status snap.amazon-ssm-agent.amazon-ssm-agent.service --no-pager
```

Confirm that the status shows:

```text
Active: inactive (dead)
```

![SSM Agent service showing inactive status on instance01](./images/instance01-inactive.png)

**12. Try to start a new Session Manager session**

From the local terminal, run:

```bash
aws ssm start-session --target i-067ffd321009afe3d --profile ssm-demo
```

Once Systems Manager detects that the agent is offline, the command returns `TargetNotConnected` instead of opening a shell.

![Session Manager connection attempt while the SSM Agent is stopped](./images/check-aws-ssm-session-status.png)

### Main Session Manager Flow

### Main Session Manager Flow

![Main Session Manager Flow](./images/MainFlow.png)
1. **EC2 gets AWS permissions.** The SSM Agent uses credentials from the EC2 instance's IAM role to communicate with Systems Manager.
2. **EC2 opens an outbound connection.** The security group attached to the EC2 network interface allows outbound HTTPS (TCP 443) to the Systems Manager VPC endpoints.
3. **The VPC endpoint accepts the connection.** The security group attached to the endpoint network interface allows inbound TCP 443 from the EC2 security group. Security groups are stateful, so return traffic is allowed automatically.
4. **The local computer requests a session.** The AWS CLI sends `aws ssm start-session`, and AWS checks whether the CLI profile's IAM identity has permission to start the session.
5. **Session Manager opens the shell.** The local plugin and the SSM Agent connect to the Session Manager service. The service relays shell input and output between the local computer and EC2 over encrypted channels.

### Session Manager vs. SSH Bastion Host

| Option | Pros | Cons | Extra AWS Costs |
| --- | --- | --- | --- |
| Session Manager | IAM-based access. No inbound SSH port or SSH key for a standard shell. No bastion to maintain. | Requires a running SSM Agent and connectivity to Systems Manager. | No additional Session Manager fee for EC2. Interface endpoints in this demo are billed per hour per AZ, plus data processing. |
| SSH Bastion Host | Works with standard SSH tools and can provide backup access if the SSM Agent is down. | Requires inbound SSH rules, SSH credential management, and bastion maintenance. | Bastion EC2 compute, EBS storage, and a public IPv4 charge if used. |
