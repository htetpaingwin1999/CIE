### Build the Packer image

```bash
cd 01-ami
packer init .
packer validate -var-file="variables.pkrvars.hcl" .
packer build -var-file="variables.pkrvars.hcl" .
```

This builds an Ubuntu 24.04 AMI with the pre-installed SSM Agent snap
removed (`sudo snap remove amazon-ssm-agent`), tagged
`<owner>-ubuntu-no-ssm-agent`. It's adapted from
[sailinnthu/aws-sessionmanager-s3-gatewayendpoint](https://gitlab.com/sailinnthu/aws-sessionmanager-s3-gatewayendpoint)'s
`amis/` folder, with an explicit `required_plugins` block added so
`packer init` resolves the `amazon-ebs` builder standalone.

### Regional images

Build one image per region using the account that owns its two spokes.
Both instances use the latest self-owned image tagged with Name
`hub-spoke-demo-ubuntu-no-ssm-agent` in Singapore and Ireland, or `htetpaingwin-ubuntu-no-ssm-agent` in Tokyo. All six install SSM Agent from
Singapore S3 at boot. See [run order](../手順.md) for the profiles.
