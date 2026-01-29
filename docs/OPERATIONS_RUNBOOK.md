# Operations Runbook (Quick)

## Service controls
- Start: `sudo systemctl start moltbot`
- Stop: `sudo systemctl stop moltbot`
- Restart: `sudo systemctl restart moltbot`
- Status: `sudo systemctl status moltbot --no-pager`

## Logs
- systemd logs: `sudo journalctl -u moltbot -n 200 --no-pager`
- bootstrap log: `sudo tail -n 200 /var/log/moltbot-bootstrap.log`

## Secrets
Secrets are stored in AWS Systems Manager Parameter Store under:
`$MOLT_PARAM_PREFIX/...`

Fetched at runtime into:
`/run/moltbot/secrets.env` (tmpfs, 0600)

## Persistent data
- `/data/.clawdbot` (state + config)
- `/data/workspace` (agent workspace)

The EBS data volume is marked Retain in CloudFormation so the volume survives stack deletion.
