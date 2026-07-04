# clawchief

Chief-of-staff agent for bdougie. Handles Gmail triage and GitHub org triage via OpenClaw.

Inspired by [snarktank/clawchief](https://github.com/snarktank/clawchief) — Ryan Carson's "Chief of Staff" starter kit. This project cherry-picks the best architectural patterns (separation of concerns, skill contracts, cron-driven sweeps) while customizing for bdougie's workflow.

> **Already deployed?** See the **[User Manual](./USER_MANUAL.md)** for daily operations, the `clawchief` CLI, troubleshooting, and Slack maintenance.

## Architecture

- `clawchief/priority-map.md` — WHO and WHAT matters (people, orgs, urgency levels)
- `clawchief/auto-resolver.md` — WHEN to act vs draft vs escalate
- `clawchief/TOOLS.md` — Environment config (emails, orgs, timezone)
- `skills/` — OpenClaw skill contracts (one per workflow)
- `cron/` — Scheduled trigger templates
- `slack-manifest.yaml` — Slack app definition for the bot

## Prerequisites (your laptop)

- `gws` — Google Workspace CLI (`npm install -g @googleworkspace/cli`)
- `gh` — GitHub CLI (`brew install gh`)
- `doctl` — DigitalOcean CLI (`brew install doctl`)
- `tapes` — Telemetry (`curl -fsSL https://download.tapes.dev/install | bash`)
- `mb` — Master Blaster (local stereOS dev only)

## First-Time Setup (DigitalOcean Droplet)

clawchief runs directly on a $12/mo Ubuntu 24.04 droplet. No VM layer, no containers.

### 1. Provision the droplet

```bash
doctl auth init
bash scripts/provision-droplet.sh
```

The script creates the droplet (1 vCPU / 2 GB RAM, SFO3), installs Node 22, OpenClaw, tapes, gh, and gws, then prints the IP and the next steps.

### 2. SSH in and clone

```bash
ssh root@<DROPLET_IP>
git clone https://github.com/bdougie/staffchief
cd clawchief
```

### 3. Set the API key

```bash
echo 'ANTHROPIC_API_KEY="sk-ant-..."' >> /etc/environment
```

### 4. Authenticate GitHub

```bash
gh auth login
# GitHub.com → HTTPS → web browser flow
```

### 5. Authenticate Google Workspace (headless)

The droplet has no browser, so do the OAuth flow on your laptop and ship the credentials over:

```bash
# On your LOCAL machine:
gws auth login                                          # opens browser
gws auth export --unmasked > /tmp/gws-creds.json
scp /tmp/gws-creds.json root@<DROPLET_IP>:/root/.config/gws/credentials.json
rm /tmp/gws-creds.json

# On the DROPLET:
echo 'GOOGLE_WORKSPACE_CLI_CREDENTIALS_FILE=/root/.config/gws/credentials.json' >> /etc/environment
gws gmail +triage --max 1   # verify
```

> If `gws auth login` complains about a missing OAuth client, run `gws auth setup` (requires `gcloud`) or create a Desktop OAuth client manually at console.cloud.google.com and save the JSON to `~/.config/gws/client_secret.json`.

### 6. Install as a systemd service

```bash
cd ~/clawchief
bash scripts/install-systemd.sh
```

This installs `clawchief.service`, enables it at boot, and starts it. clawchief is now persistent across reboots.

### 7. Set up the Slack bot (optional but recommended)

1. Open https://api.slack.com/apps → **Create New App** → **From a manifest**
2. Paste the contents of [`slack-manifest.yaml`](./slack-manifest.yaml)
3. **Install to Workspace** → copy the **Bot User OAuth Token** (`xoxb-...`)
4. **Basic Information** → **App-Level Tokens** → Generate Token and Scopes → add `connections:write` → copy the token (`xapp-...`)
5. Wire it up on the droplet:
   ```bash
   openclaw channels add --channel slack --bot-token <xoxb-...> --app-token <xapp-...>
   systemctl restart clawchief
   ```
6. DM the bot in Slack — it'll print a pairing code in the journal. Approve it:
   ```bash
   openclaw pairing approve slack <CODE>
   ```

### 8. Install the `clawchief` shell helper

On your laptop, add to `~/.zshrc`:

```bash
source ~/code/papercomputeco/staffchief/scripts/clawchief.sh
```

Reload your shell and run `clawchief help`. From here on, see the **[User Manual](./USER_MANUAL.md)**.

## Skills

| Skill | What it does |
|---|---|
| `gmail-triage` | Triage unread Gmail inbox: classify, label, archive, star, draft replies |
| `github-org-triage` | Flag stale PRs, blocked issues, CI failures across a GitHub org |

## Local Development (stereOS)

For iterating on skills/policy without touching the live droplet:

```bash
mb up
mb ssh clawchief
bash /workspace/scripts/install.sh
bash /workspace/scripts/start.sh
```

## Cost

| Component | Cost |
|---|---|
| DigitalOcean Droplet (2 GB) | $12/mo |
| Anthropic API | variable |
| **Total** | ~$12/mo + API costs |
