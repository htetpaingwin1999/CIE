### Install SessionManager Plugin on your laptop
```
https://docs.aws.amazon.com/systems-manager/latest/userguide/install-plugin-macos-overview.html
```

```
curl "https://s3.amazonaws.com/session-manager-downloads/plugin/latest/mac_arm64/session-manager-plugin.pkg" -o "session-manager-plugin.pkg"
```

```
sudo installer -pkg session-manager-plugin.pkg -target /

sudo ln -s /usr/local/sessionmanagerplugin/bin/session-manager-plugin /usr/local/bin/session-manager-plugin
```

```
rm -rf session-manager-plugin.pkg 
```

### Terraform Outputs

```hcl
instance_ids = {
  "instance01" = "i-010cfd6b7ef2072b3"
  "instance02" = "i-05554556d38138e6d"
  "instance03" = "i-0286e52377732ba91"
}
session_manager_commands = {
  "instance01" = "aws ssm start-session --target i-010cfd6b7ef2072b3"
  "instance02" = "aws ssm start-session --target i-05554556d38138e6d"
  "instance03" = "aws ssm start-session --target i-0286e52377732ba91"
}
session_manager_role_arn = "arn:aws:iam::798815401897:role/frontend-session-manager-s3-gateway-role"
vpc_endpoints = {
  "ec2_messages" = "vpce-02fc25cd0225b3199"
  "ssm" = "vpce-0f915434acbbfb9f0"
  "ssm_messages" = "vpce-0fb30b089f58455af"
}
```

### Infra Design
### Custom Ubuntu AMI

All three private instances use the custom Ubuntu AMI `ami-0a054aa416dbc5beb`, which was built without SSM Agent.

![EC2 console showing the custom Ubuntu AMI ID and name](images/custom-ubuntu-ami.png)

### AWS-managed S3 prefix list

The private route tables for subnets 01 and 02 use the Tokyo S3 prefix list (`pl-61a54008`) as the destination for traffic routed through the S3 Gateway Endpoint.

![AWS-managed Tokyo S3 prefix list pl-61a54008](images/s3-managed-prefix-list.png)

### S3 Gateway Endpoint route tables

Only route tables 01 and 02 are associated with the S3 Gateway Endpoint.

![S3 Gateway Endpoint associated with private route tables 01 and 02](images/s3-gateway-route-tables.png)

### SSM interface endpoint details

The endpoint show the SSM service name, VPC, and endpoint status.

![General information of the SSM interface endpoint](images/ssm-endpoint-details.png)

### SSM endpoint network interfaces

The network interface view shows the private IP addresses and subnets used by the endpoint.

![Network interfaces of the SSM interface endpoint](images/ssm-endpoint-network-interfaces.png)

## To Connect to your private EC2 instances
### To connect to private instance 01
![Session Manager connected to private instance 01](images/instance-01-connected.png)

```
$ aws ssm start-session --target i-010cfd6b7ef2072b3
```
Starting session with SessionId: free-master-user-43oe6gdgbxqk7e649o8ep9up2a
$ ip addr
1: lo: <LOOPBACK,UP,LOWER_UP> mtu 65536 qdisc noqueue state UNKNOWN group default qlen 1000
    link/loopback 00:00:00:00:00:00 brd 00:00:00:00:00:00
    inet 127.0.0.1/8 scope host lo
       valid_lft forever preferred_lft forever
    inet6 ::1/128 scope host noprefixroute 
       valid_lft forever preferred_lft forever
2: enX0: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 9001 qdisc fq_codel state UP group default qlen 1000
    link/ether 06:ff:fd:d2:74:bf brd ff:ff:ff:ff:ff:ff
    inet 10.0.253.48/24 metric 100 brd 10.0.253.255 scope global dynamic enX0
       valid_lft 2233sec preferred_lft 2233sec
    inet6 fe80::4ff:fdff:fed2:74bf/64 scope link 
       valid_lft forever preferred_lft forever
$
$ hostname
ip-10-0-253-48
$ cd /tmp
$ ls -la
total 36712
drwxrwxrwt 12 root root     4096 Dec  5 06:31 .
drwxr-xr-x 22 root root     4096 Dec  5 06:30 ..
drwxrwxrwt  2 root root     4096 Dec  5 06:30 .ICE-unix
drwxrwxrwt  2 root root     4096 Dec  5 06:30 .X11-unix
drwxrwxrwt  2 root root     4096 Dec  5 06:30 .XIM-unix
drwxrwxrwt  2 root root     4096 Dec  5 06:30 .font-unix
-rw-r--r--  1 root root 37540438 Nov 11 21:17 amazon-ssm-agent.deb
drwx------  2 root root     4096 Dec  5 06:30 snap-private-tmp
drwx------  3 root root     4096 Dec  5 06:30 systemd-private-ddf07a6a7d654ad2b08a8bcb3b63722f-ModemManager.service-KHbjcx
drwx------  3 root root     4096 Dec  5 06:30 systemd-private-ddf07a6a7d654ad2b08a8bcb3b63722f-chrony.service-sUBxfB
drwx------  3 root root     4096 Dec  5 06:30 systemd-private-ddf07a6a7d654ad2b08a8bcb3b63722f-polkit.service-Hc8Bdu
drwx------  3 root root     4096 Dec  5 06:30 systemd-private-ddf07a6a7d654ad2b08a8bcb3b63722f-systemd-logind.service-m2Qo4Q
drwx------  3 root root     4096 Dec  5 06:30 systemd-private-ddf07a6a7d654ad2b08a8bcb3b63722f-systemd-resolved.service-KrKWpF
```

### To connect to private instance 02

```
aws ssm start-session --target i-05554556d38138e6d
```
Instance 02 — Not connected

The S3 route is available, but the instance has no user data script to install SSM Agent.
```
![Session Manager status for private instance 02](images/instance-02-not-connected.png)
```
### To connect to private instance 03

```
aws ssm start-session --target i-0286e52377732ba91
```
Instance 03 — Not connected

The instance has an installation script, but route table 03 has no S3 Gateway Endpoint route for the installer download.
```
![Session Manager status for private instance 03](images/instance-03-not-connected.png)
```

### Instance test summary

All three instances use the same custom Ubuntu AMI (`ami-0a054aa416dbc5beb`), which does not include SSM Agent.
| Instance | S3 Gateway Endpoint route | SSM Agent install script | Session Manager result |
| --- | --- | --- | --- |
| 01 | Yes | Yes | Connected. The script downloaded the installer from Tokyo S3 and started SSM Agent. |
| 02 | Yes | No | Not connected. The instance can reach S3, but SSM Agent was never installed. |
| 03 | No | Yes | Not connected. The script could not download the installer from Tokyo S3. |

### How the S3 Gateway Endpoint works
1. The EC2 user data script tries to download the SSM Agent installer from Tokyo S3 (`ap-northeast-1`).
2. The subnet's route table matches the destination against the AWS-managed S3 prefix list (`pl-61a54008`) and directs matching traffic to the S3 Gateway Endpoint.
3. Only the route tables for subnets 01 and 02 are associated with the endpoint. Instances in those subnets can reach Tokyo S3 without a NAT gateway or internet gateway.
4. Once SSM Agent is installed and running, it uses the `ssm` and `ssmmessages` interface endpoints over HTTPS (`443`) to register and support Session Manager connections.

In this demo, the S3 Gateway Endpoint provides the installer download path. The Systems Manager interface endpoints provide the connection path for the running agent.
```
![Main Flow](images/mainflow.png)
```


### SSM Agent installer files locations
* [How to install SSM Agent at launch](https://repost.aws/knowledge-center/install-ssm-agent-ec2-linux)
* On Ubuntu Server 16.04 LTS 64-bit (Snap), 18.04, 20.04, 22.04 LTS, 23.10, 24.04 LTS, 24.0, and 25.04, SSM Agent installer files, including agent binaries and config files, are stored in the following directory: `/snap/amazon-ssm-agent/current/`. 

* If you make changes to any configuration files in this directory, then you must copy these files from the `/snap directory to the /etc/amazon/ssm/ directory`. Log and library files haven't changed (/var/lib/amazon/ssm, /var/log/amazon/ssm).

* On Ubuntu Server 18.04, 20.04, 22.04 LTS, 23.10, 24.04 LTS, 24.0, and 25.04, we recommend you only use Snaps.

### How to Verify SSM Agent Availability from your laptop
* `aws s3 ls s3://amazon-ssm-ap-northeast-1/latest/ --region ap-northeast-1`
```
aws s3 ls s3://amazon-ssm-ap-northeast-1/latest/debian_amd64/ --region ap-northeast-1
26-11-12 06:17:12       5701 amazon-ssm-agent.assert
2026-11-12 06:17:12   37540438 amazon-ssm-agent.deb
2015-12-24 04:04:54        243 amazon-ssm-agent.deb.2015-12-15T18_07_02.851Z
2026-11-12 06:17:13        595 amazon-ssm-agent.deb.sig
2026-11-12 06:17:12   30695424 amazon-ssm-agent.snap
2026-11-12 06:17:12       3123 install-deb.sh
2015-12-24 04:04:55        243 install-deb.sh.2015-12-15T18_07_06.816Z
2026-11-12 06:17:12       2050 install-snap.sh
2026-11-12 06:17:13   10676048 ssm-setup-cli
2026-11-12 06:17:13        595 ssm-setup-cli.sig
```

### Gateway endpoints for Amazon S3

* Gateway VPC endpoints provide reliable connectivity to Amazon S3 and DynamoDB without requiring an internet gateway or a NAT device for your VPC. Gateway endpoints do not use AWS PrivateLink, unlike other types of VPC endpoints.

* [Types of VPC endpoints for Amazon S3](https://docs.aws.amazon.com/AmazonS3/latest/userguide/privatelink-interface-endpoints.html#types-of-vpc-endpoints-for-s3)
    * Gateway endpoints for Amazon S3 (Not billed)
    * Interface endpoints for Amazon S3 (Billed)

* Gateway endpoints for Amazon S3
    * Use Route Table entries to redirect S3 traffic
    * Do NOT use AWS PrivateLink
    * NO Private Hosted Zones
    * Uses public S3 DNS names
    * Cost: Free

* Interface endpoints for Amazon S3
    * Use Private DNS (Private Hosted Zones) via Route53
    * Use AWS PrivateLink
    * Cost: Billed

* To explore further: [VPC Endpoint Strategy for Amazon S3](https://aws.amazon.com/blogs/architecture/choosing-your-vpc-endpoint-strategy-for-amazon-s3/)
