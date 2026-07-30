# Notifications Stack — Unified Push Notification Center

Centralized notification routing for all HomeLab services via ntfy + Gotify.

## Services

| Service | Image | Port | URL |
|---------|-------|------|-----|
| ntfy | `binwiederhier/ntfy:v2.11.0` | 8100 | `https://ntfy.${DOMAIN}` |
| Gotify | `gotify/server:2.5.0` | 8085 | `https://gotify.${DOMAIN}` |

## Quick Start

```bash
cp .env.example .env
nano .env  # Set DOMAIN
docker compose up -d
```

## Unified Notification Script

All scripts should use `scripts/notify.sh` — do NOT call ntfy/Gotify APIs directly.

```bash
./scripts/notify.sh <topic> <title> <message> [priority]

# Examples
./scripts/notify.sh homelab-test "Test" "Hello World"
./scripts/notify.sh homelab-alerts "Disk Full" "/data is 95% full" high
./scripts/notify.sh backup-status "Backup Done" "All stacks backed up OK"
```

Priority levels: `min`, `low`, `default`, `high`, `urgent`

## Service Integrations

### Alertmanager → ntfy

Edit `config/alertmanager/alertmanager.yml` in the monitoring stack:

```yaml
route:
  receiver: ntfy
  routes:
    - matchers: ['severity = "critical"']
      receiver: ntfy-critical

receivers:
  - name: ntfy
    webhook_configs:
      - url: 'http://ntfy:80/homelab-alerts'
        send_resolved: true
  - name: ntfy-critical
    webhook_configs:
      - url: 'http://ntfy:80/homelab-alerts?priority=high&tags=rotating_light'
        send_resolved: true
```

### Watchtower → ntfy

Set in Watchtower environment:

```yaml
environment:
  - WATCHTOWER_NOTIFICATION_URL=ntfy://ntfy:80/homelab-updates?priority=default&tags=container
  - WATCHTOWER_NOTIFICATION_TEMPLATE="{{.Message}}"
```

Or via `notify.sh`:
```bash
# In a post-update hook:
./scripts/notify.sh homelab-updates "Container Updated" "{{.Name}} updated to {{.ImageName}}" default
```

### Gitea → ntfy

1. Go to: Repository → Settings → Webhooks → Add webhook
2. URL: `https://ntfy.${DOMAIN}/gitea-events`
3. Content type: `application/json`
4. Trigger: Push events, Pull requests

Or use Gitea's built-in notification system pointing to ntfy webhook.

### Home Assistant → ntfy

Add to `configuration.yaml`:

```yaml
notify:
  - name: ntfy
    platform: rest
    resource: https://ntfy.${DOMAIN}/home-assistant
    method: POST
    title_param_name: title
    message_param_name: message
    data:
      priority: high
      tags: home
```

Usage in automation:
```yaml
automation:
  - trigger:
      - platform: state
        entity_id: binary_sensor.front_door
        to: "on"
    action:
      - service: notify.ntfy
        data:
          title: "Front Door Opened"
          message: "Someone opened the front door"
```

### Uptime Kuma → ntfy

1. Go to: Settings → Notifications → Add Notification
2. Type: ntfy
3. Server URL: `https://ntfy.${DOMAIN}`
4. Topic: `uptime-monitor`
5. Priority: High (for down alerts)

### Backup Script → ntfy

The `scripts/backup.sh` already uses ntfy for notifications. Configure:

```env
# In stacks/backup/.env
NTFY_URL=https://ntfy.${DOMAIN}
NTFY_TOPIC=homelab-backups
```

## ntfy Configuration

Key settings in `config/ntfy/server.yml`:

| Setting | Value | Description |
|---------|-------|-------------|
| `auth-default-access` | `deny-all` | Require auth for all topics |
| `behind-proxy` | `true` | Trust X-Forwarded-For from Traefik |
| `cache-duration` | `12h` | Cache messages for 12 hours |
| `attachment-total-size-limit` | `5G` | Max total attachments |

## User Management

```bash
# Create admin user
docker exec ntfy ntfy user add --role admin admin

# Create read-write user for a specific topic
docker exec ntfy ntfy user add homelab-bot
docker exec ntfy ntfy access homelab-bot homelab-alerts read-write

# List users
docker exec ntfy ntfy user list
```

## Topics

| Topic | Purpose | Priority |
|-------|---------|----------|
| `homelab-alerts` | Alertmanager alerts | high |
| `homelab-updates` | Watchtower container updates | default |
| `homelab-backups` | Backup success/failure | default |
| `gitea-events` | Gitea push/PR events | low |
| `home-assistant` | HA automations | high |
| `uptime-monitor` | Uptime Kuma alerts | high |
| `homelab-test` | Testing | min |