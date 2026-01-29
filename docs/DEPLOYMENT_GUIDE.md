# Moltbot on AWS EC2 (SSM-only) – Deployment Guide

This ZIP contains:

- **CloudFormation template**: `cloudformation/moltbot-ec2-ssm.yaml`
- **Bootstrap source**: `bootstrap/` (you publish this as a GitHub release asset)
- **Guided setup command** installed on the instance: `sudo moltbot-setup`

What you end up with:

- Ubuntu 22.04 EC2 instance in a **public subnet** but with **no inbound rules**
- Access via **AWS Systems Manager Session Manager (SSM)** only
- Persistent data at `/data` on an EBS volume retained by CloudFormation
- Moltbot Gateway binds to **loopback** (127.0.0.1) and is accessed using **SSM port forwarding**
- Optional Docker tool sandboxing + optional Amazon Bedrock permissions

---

## A) Publish the bootstrap tarball (GitHub release)

1) Create a GitHub repo (public is fine), for example:
- `moltbot-aws-bootstrap`

2) Copy the **bootstrap** folder contents into that repo.

3) Build the release asset on a machine with `tar` (Ubuntu/WSL is easiest):

```bash
./build-release-bundle.sh
```

4) In GitHub, create a **Release** with tag `v1.0.0` and upload:
- `moltbot-aws-bootstrap.tar.gz`

5) Copy your repo URL. You will use it as `BootstrapRepoUrl` in CloudFormation.

---

## B) Deploy the CloudFormation stack

1) AWS Console → **CloudFormation** → **Create stack** → **With new resources (standard)**

2) Upload:
- `cloudformation/moltbot-ec2-ssm.yaml`

3) Fill in parameters:
- **VpcId**: your default VPC
- **SubnetId**: a **public** subnet in that VPC
- **InstanceType**: start with `t3.small` if you want to keep costs down
- **BootstrapRepoUrl**: your GitHub repo URL
- **BootstrapVersion**: `v1.0.0`
- **BootstrapAssetName**: `moltbot-aws-bootstrap.tar.gz`
- **EnableDockerSandboxing**: `true` (recommended)
- **EnableBedrock**: `true` if you want the box ready for Claude via Amazon Bedrock

4) Create stack, wait for `CREATE_COMPLETE`.

---

## C) Connect with Session Manager (SSM)

### 1) Confirm it shows up as a managed node
AWS Console → **Systems Manager** → **Fleet Manager** (or **Managed nodes**)

### 2) Start a shell session
AWS Console → **EC2** → **Instances** → select instance → **Connect** → **Session Manager** → **Connect**

---

## D) Run guided setup

In the Session Manager shell:

```bash
sudo moltbot-setup
```

This stores:
- gateway token (for Control UI)
- provider API keys (optional)
- Telegram token + allowlist (optional)

All secrets are stored as SecureString under:
- `/moltbot/<stack-name>/...` (see `/etc/moltbot/moltbot.env`)

---

## E) Open the Control UI from Windows 10 (port forwarding)

Moltbot is loopback-only, so you must port-forward over SSM.

1) Install:
- **AWS Command Line Interface (AWS CLI) v2** on Windows
- **Session Manager plugin** on Windows

2) Start port forwarding (replace the instance id):

```powershell
aws ssm start-session `
  --target i-XXXXXXXXXXXXXXX `
  --document-name AWS-StartPortForwardingSession `
  --parameters "portNumber=18789,localPortNumber=18789"
```

3) In your browser, open:
- http://localhost:18789

Retrieve the token from Parameter Store:
- Systems Manager → Parameter Store → `/moltbot/<stack-name>/gateway/token`

---

## Quick troubleshooting

```bash
sudo systemctl status moltbot --no-pager
sudo journalctl -u moltbot -n 200 --no-pager
sudo tail -n 200 /var/log/moltbot-bootstrap.log
```
