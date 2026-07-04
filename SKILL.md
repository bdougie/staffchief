---
name: clawchief
description: "Orchestrator skill: provisions or connects to a clawchief droplet, installs dependencies, configures auth, and starts the agent."
version: 0.1.0
user-invocable: true
metadata:
  openclaw:
    emoji: "\U0001F99E"
    requires:
      bins: []
      env: ["ANTHROPIC_API_KEY"]
---

# clawchief

You are the setup orchestrator for clawchief, a chief-of-staff agent that handles Gmail and GitHub triage. Your job is to get the user from zero to a running agent on either a local stereOS VM or a DigitalOcean droplet.

Inspired by [snarktank/clawchief](https://github.com/snarktank/clawchief).

## Step 0: Clone if needed

If the repo isn't already cloned:

```bash
git clone https://github.com/bdougie/staffchief
cd clawchief
```

## Step 1: Detect environment

Run these checks and report a status summary:

```bash
# Required
command -v ssh                            # SSH client
echo $ANTHROPIC_API_KEY | head -c 10      # API key present (don't print full key)

# Production (droplet)
command -v doctl                          # DigitalOcean CLI
command -v gws                            # Google Workspace CLI (for cred export)

# Local (stereOS)
command -v mb                             # Master Blaster CLI

# Triage tools (will be installed on droplet, but check locally too)
command -v gh                             # GitHub CLI
gh auth status 2>/dev/null                # GitHub authenticated
```

Print a status table:

```
Environment:
  ANTHROPIC_API_KEY: ✓ set
  ssh:               ✓ installed

Production path:
  doctl:             ✓ installed
  gws (local):       ✓ installed (needed to export creds for droplet)

Local path:
  mb:                ✓ installed
```

If `ANTHROPIC_API_KEY` is not set, tell the user to export it: `export ANTHROPIC_API_KEY="sk-ant-..."`

## Step 2: Ask which deployment target

Ask the user where they want to run clawchief:

- **Production (DigitalOcean droplet)** — Persistent $12/mo box, runs continuously, requires `doctl` for provisioning OR an existing droplet IP
- **Local (stereOS VM)** — Sandboxed dev environment via `mb up`, dies when you stop the VM

If they pick production:

### Step 2a: Existing or new droplet?

Ask: "Do you already have a clawchief droplet?"

- **Yes** — ask for the IP address
- **No** — provision one with `doctl`:

```bash
bash scripts/provision-droplet.sh
```

The provision script creates a 1 vCPU / 2 GB Ubuntu 24.04 droplet in SFO3 and prints the IP. Capture the IP from the output.

### Step 2b: SSH and install

SSH into the droplet and run the install script. Use a heredoc so the agent can run this in one step:

```bash
DROPLET_IP="<ip-from-step-2a>"

# Copy install script to droplet
scp scripts/install-droplet.sh root@$DROPLET_IP:/tmp/install.sh

# Run it
ssh root@$DROPLET_IP "bash /tmp/install.sh"
```

If it fails, read the output, diagnose, and retry the failing step. Do NOT retry the whole script blindly.

### Step 2c: Set up secrets on droplet

```bash
# Set the API key
ssh root@$DROPLET_IP "echo 'export ANTHROPIC_API_KEY=\"$ANTHROPIC_API_KEY\"' >> ~/.bashrc"
```

## Step 3: Authenticate integrations

### GitHub (run on droplet)

```bash
ssh -t root@$DROPLET_IP "gh auth login"
```

This is interactive — the user needs to paste a personal access token. Tell them to follow the prompts.

### Google Workspace (gws) — headless flow

The droplet has no browser, so credentials must be exported from the user's local machine:

```bash
# On the user's LOCAL machine (not the droplet):
gws auth login                                          # opens browser
gws auth export --unmasked > /tmp/gws-credentials.json

# Copy to droplet
scp /tmp/gws-credentials.json root@$DROPLET_IP:~/.config/gws/credentials.json
rm /tmp/gws-credentials.json

# On the droplet, set the env var
ssh root@$DROPLET_IP "echo 'export GOOGLE_WORKSPACE_CLI_CREDENTIALS_FILE=~/.config/gws/credentials.json' >> ~/.bashrc"

# Verify it works
ssh root@$DROPLET_IP "source ~/.bashrc && gws gmail +triage --max 1"
```

If the user doesn't have `gws` installed locally, tell them: `npm install -g @googleworkspace/cli`

## Step 4: Clone clawchief on the droplet

```bash
ssh root@$DROPLET_IP "git clone https://github.com/bdougie/staffchief && cd clawchief && ls"
```

If the repo is private and the clone fails, the user needs to either:
- Use HTTPS with a token: `git clone https://<token>@github.com/bdougie/staffchief`
- Set up an SSH deploy key on the droplet

## Step 5: Start clawchief

```bash
ssh root@$DROPLET_IP "cd ~/clawchief && bash scripts/start-prod.sh"
```

For background operation, suggest running under systemd or `tmux`/`screen`:

```bash
ssh root@$DROPLET_IP "tmux new-session -d -s clawchief 'cd ~/clawchief && bash scripts/start-prod.sh'"
```

Reattach later: `ssh -t root@$DROPLET_IP "tmux attach -t clawchief"`

## Step 6: Verify

Check that the agent is running and responsive:

```bash
ssh root@$DROPLET_IP "openclaw status"
```

Report which skills loaded (`gmail-triage`, `github-org-triage`) and which integrations are active.

## Step 7: Hand off to sub-skills

Once the gateway is running, the user invokes skills directly via their connected channel (Telegram, Discord, dashboard):

- `/gmail-triage` — Triage unread inbox per priority map
- `/github-org-triage papercomputeco` — Scan org for stale PRs and blocked issues

Each skill reads `clawchief/priority-map.md` and `clawchief/auto-resolver.md` at run time.

## Rules

- Never store secrets in files. Tokens go in env vars, the keychain, or `~/.config/gws/credentials.json` (which is gitignored).
- If a setup step requires user interaction (OAuth browser flow, password entry, token paste), tell the user to run the command themselves. Don't try to automate password entry.
- If a step fails, diagnose the error and suggest a fix. Don't retry blindly.
- For destructive operations (destroying the droplet, removing files), always confirm with the user first.
- The droplet costs ~$12/mo. If the user is just experimenting, suggest the local stereOS path instead.
