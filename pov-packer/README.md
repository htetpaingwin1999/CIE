## Install Packer

### macOS

With Homebrew installed, run the following in Terminal.

```bash
brew tap hashicorp/tap
brew install hashicorp/tap/packer
```

Verify the installation.

```bash
packer version
```

### Windows

1. Download the Windows ZIP from the [official Packer download page](https://developer.hashicorp.com/packer/install). Choose **AMD64** for a 64-bit Intel or AMD PC.
2. Extract `packer.exe` to a folder such as `C:\Tools\Packer`.
3. Search for **Edit environment variables for your account** in the Start menu. Under **User variables**, select **Path → Edit → New** and add `C:\Tools\Packer`.
4. Open a new PowerShell window and verify the installation.

```powershell
packer version
```

If you are using the VS Code terminal, restart VS Code after updating `Path`.


## Build an Ubuntu AMI Without SSM Agent

This lab uses Packer to build a custom Ubuntu 24.04 AMI without
AWS Systems Manager Agent (SSM Agent). Packer automates the EC2
launch, SSH connection, agent removal, and AMI creation.

### Build Process

1. **Select a public base AMI.** Packer selects the most recent Ubuntu
   24.04 LTS AMD64 server AMI published by Canonical in the configured
   AWS region.
2. **Launch a temporary EC2 instance.** The intended setup uses a
   public subnet with a route to an internet gateway, a public IP
   address, and outbound internet access. Inbound SSH on TCP port 22
   is allowed from the machine running Packer.
3. **Connect over SSH.** Packer logs in to the temporary EC2 instance
   as the `ubuntu` user.
4. **Remove SSM Agent.** The shell provisioner waits 10 seconds and
   runs `sudo snap remove amazon-ssm-agent` on the instance.
5. **Create the custom AMI.** Packer creates an AMI from the configured
   instance and terminates the temporary build instance. EC2 instances
   launched from the new AMI inherit the image without SSM Agent.

### AMI Visibility

The Canonical base AMI is public. The resulting custom AMI is private
with the current configuration because `ami_groups = ["all"]` is
commented out.

### Network Configuration

The current template specifies SSH as the communicator and `ubuntu`
as the login user. The public subnet, public IP assignment, and
SSH source restriction still need to be configured for the intended
network setup.


### Install the Latest Amazon Plugin
 
```bash
packer plugins install github.com/hashicorp/amazon
```

See the [official Amazon plugin releases](https://releases.hashicorp.com/packer-plugin-amazon/)
for available versions.

### How to Verify the Amazon Plugin Installation

```bash
packer plugins installed
```

If the output includes `packer-plugin-amazon`, the Amazon plugin is installed.

### Expected Output
/Users/htetpaingwin/.config/packer/plugins/github.com/hashicorp/amazon/packer-plugin-amazon_v1.8.4_x5.0_darwin_arm64

### Build Packer Image
```bash
packer build -var-file="variables.pkrvars.hcl" .
```

## Packer AMI Build Screenshots

### Public Ubuntu Base AMI

![Public Ubuntu base AMI](./images/public-ami-image.png)

### Before Creating the Custom AMI

![EC2 instance before AMI creation](./images/before-create-ami-image.png)

### AMI Configuration

![Custom AMI configuration](./images/ami-image-configuration.png)

### Packer Build Output

![Packer build output](./images/ami-build.png)

### Resulting Custom AMI

![Custom AMI created by Packer](./images/ami-image.png)