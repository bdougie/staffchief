# clawchief User Manual

Day-to-day operating guide for clawchief once it's deployed. For first-time provisioning see the [README](./README.md).

---

## Quick Reference Card

| I want to... | Run |
|---|---|
| Talk to the agent | DM `@clawchief` in Slack (Paper Compute Company workspace) |
| See if it's running | `clawchief status` |
| Tail live logs | `clawchief logs` |
| Restart after a config change | `clawchief restart` |
| Pull the latest from git | `clawchief pull && clawchief restart` |
| Approve a new Slack user | `clawchief "openclaw pairing approve slack <CODE>"` |
| Change the default model | `clawchief "openclaw config set agents.defaults.model anthropic/claude-opus-4-6"` |
| SSH in interactively | `clawchief` |
| Run any command on the box | `clawchief "<command>"` |

---

## The `clawchief` Shell Helper

A shell function that wraps SSH to the droplet (`root@<droplet-ip>`) and exposes shortcuts for common operations.

### Install

Add to your `~/.zshrc` (or `~/.bashrc`):

```bash
source ~/code/papercomputeco/staffchief/scripts/clawchief.sh
```

> If you renamed your local directory to `clawchief/` to match the repo, use that path instead.

Reload your shell (`exec zsh` or open a new tab) and verify:

```bash
clawchief help
```

### All subcommands

```
clawchief                       SSH in interactively
clawchief logs                  Tail /var/log/clawchief.log (gateway)
clawchief journal               Tail systemd journal for clawchief.service
clawchief tmux                  Attach to a tmux session named clawchief (legacy)
clawchief start                 systemctl start clawchief
clawchief stop                  systemctl stop clawchief
clawchief restart               systemctl restart clawchief
clawchief status                openclaw status
clawchief skills                List loaded skills
clawchief config                Print openclaw.json (contains secrets!)
clawchief pull                  git pull on the droplet
clawchief slack-test "msg"      Send a test DM from clawchief to bdougie
clawchief "<command>"           Run any command on the droplet
```

### Override the host

If the droplet IP changes (reprovision, region move, etc.), set `CLAWCHIEF_HOST` in your shell profile:

```bash
export CLAWCHIEF_HOST=root@<new-ip>
```

### LinkedIn connections (Connections.csv)

The `linkedin-followups` and `calendar-prep` skills read your LinkedIn connections from a CSV at the staffchief repo root. The file is **gitignored** (it contains emails) so it doesn't ride the normal `git pull` deploy path — you ship it to the droplet directly with `clawchief connections-sync`. Update weekly:

1. **Re-export from LinkedIn** — Settings & Privacy → Data privacy → *Get a copy of your data* → check **Connections** → request the archive. LinkedIn emails it within a few minutes.
2. **Drop into the repo root** — replace `Connections.csv` at the staffchief root with the new file.
3. **Sync to the droplet:**
   ```bash
   cd ~/code/papercomputeco/staffchief   # wherever the repo lives
   clawchief connections-sync
   # ✓ synced 388K → root@<droplet-ip>:/root/clawchief/Connections.csv
   ```

That's it. The skills find the header row by looking for `First Name,` (LinkedIn's export has a 2–4 line preamble), so don't strip the preamble manually.

**Outreach exclusion lists** live at `outreach/<list>.txt` — one LinkedIn URL per line, gitignored because they name real people. The followups digest skips anyone listed in any file there. To log new outreach, either DM clawchief "log `<url>` to `demo` outreach" (it appends on the droplet) or do it manually from the laptop:

```bash
echo 'https://www.linkedin.com/in/example' >> outreach/demo.txt
scp outreach/*.txt "$CLAWCHIEF_HOST:/root/clawchief/outreach/"
```

See [`outreach/README.md`](./outreach/README.md) for the file format.

---

## Talking to the Agent (Slack)

clawchief is a Slack app in the **Paper Compute Company** workspace. App ID: `A0ARWFYEJBB`. Slack user: `clawchief`.

### Open the DM

Slack sometimes hides app DMs. To find the bot:

1. **Cmd+K** → type `clawchief` → select it
2. Or click **+** next to "Direct messages" in the sidebar → type `clawchief`
3. Or look under **Apps** in the left sidebar

### First-time pairing (per user)

OpenClaw is **personal-by-default**: when a new Slack user first DMs the bot, the gateway emits a pairing code instead of responding. Approve it from your laptop:

```bash
clawchief "openclaw pairing approve slack <CODE>"
```

After approval, that user can talk to the agent in DMs.

### Channel mentions

For `@clawchief` mentions in channels to work, three things must be true:

1. The bot is invited to the channel (`/invite @clawchief`)
2. The user mentioning the bot is in `channels.slack.allowFrom`
3. `channels.slack.groupPolicy` is set to `open` (default is `allowlist` which blocks everything)

Set these once per user/config:

```bash
clawchief "openclaw config set channels.slack.allowFrom '[\"user:YOUR_SLACK_MEMBER_ID\"]'"
clawchief "openclaw config set channels.slack.groupPolicy open"
clawchief restart
```

The Slack manifest must also declare the channel scopes (`channels:history`, `channels:read`, `groups:history`, `groups:read`, `mpim:history`, `mpim:read`) and event subscriptions (`message.channels`, `message.groups`, `message.mpim`). See [`slack-manifest.yaml`](./slack-manifest.yaml).

### Access control & threat model

clawchief is **personal by default**. Here's what's locked down and what isn't.

**Who can trigger the agent:**

| Vector | Allowed | Control |
|---|---|---|
| You DMing clawchief | ✅ | Paired via `openclaw pairing approve slack <CODE>` |
| You @-mentioning in channels | ✅ | Your user ID is in `channels.slack.allowFrom` |
| Coworker DMing clawchief | ❌ | They get nothing; a pairing code is generated in the droplet logs that only you can approve |
| Coworker @-mentioning clawchief in a shared channel | ❌ | Event dropped — they're not in `allowFrom` |

**Verify who's currently authorized:**

```bash
clawchief "openclaw config get channels.slack.allowFrom"
clawchief "openclaw devices list"
```

**The real risk: channel reading context.** This is the non-obvious part.

When you ask clawchief something in a channel (or even ask it to "summarize recent activity"), it uses `channels:history` / `groups:history` scopes to read the channel's recent messages as context for its response. That means:

> **Anything a coworker types in a channel where clawchief is a member can flow into the agent's context window, and from there into responses you see.**

Concretely:
- HR channel conversation about compensation → clawchief can read it if invited
- Private legal discussion → same
- Strategy debates, customer complaints, salary info — all fair game for ingestion if clawchief is invited to that channel

**Mental model:**

> Only invite clawchief to channels where you're comfortable with the content flowing into its context window. The pairing/allowFrom layer stops *others* from triggering it, but membership determines what it *sees*.

**Safe-by-default recipe:**

1. Keep clawchief out of shared confidential channels (HR, legal, strategy, customer support)
2. For private work with clawchief, create a personal channel like `#clawchief-bdougie` that only you and the bot are in
3. Let it DM you — DMs are scoped per-user and don't leak across people
4. When in doubt about a channel, `/kick @clawchief` and move the conversation to DM

**Tightening further** (if a channel leak becomes a concern later):

```bash
# Disable channel mode entirely — clawchief only works in DMs
clawchief "openclaw config set channels.slack.groupPolicy disabled"
clawchief restart
```

Or switch to an explicit channel allowlist (bot only listens in specific channels you name):

```bash
# Back to default: only these channel IDs get events
clawchief "openclaw config set channels.slack.groupPolicy allowlist"
# Then set channels.slack.channels.allowlist to the channel IDs you want
```

### What to ask it

- "list the open PRs in papercomputeco"
- "run github-org-triage on papercomputeco"
- "triage my unread inbox"
- "summarize what's blocked"
- "what's in my inbox from the past 24 hours from anyone in tier 1"

The agent uses the policy in `clawchief/priority-map.md` and `clawchief/auto-resolver.md` to decide what to act on vs flag vs ignore.

---

## Skills

Skills live in `skills/<name>/SKILL.md` and are copied into OpenClaw on every gateway start.

| Skill | What it does | Reads |
|---|---|---|
| `gmail-triage` | Classify unread inbox, label/archive/star, draft replies | `gws` CLI + priority-map.md |
| `github-org-triage` | Flag stale PRs, blocked issues, CI failures across an org | `gh` CLI + priority-map.md |
| `granola` | Read Granola meeting transcripts and notes | local `~/granola-meetings/` synced from cloud |
| `linear` (openclaw-linear) | Manage Linear issues, projects, teams | `linear` CLI + Linear API key |

To list what's loaded:

```bash
clawchief skills
```

To force a reload after editing a skill or policy file locally:

```bash
git push                   # from your laptop
clawchief pull             # syncs the repo on the droplet
clawchief restart          # restart the gateway, which copies skills back into OpenClaw
```

### Adding new skills from ClawHub

ClawHub (https://clawhub.ai) is OpenClaw's community skill marketplace. The `clawhub` CLI is installed on the droplet by `install-droplet.sh`.

```bash
# Search for skills
clawchief "clawhub search <query>"

# Inspect a skill before installing (description, owner, version, license)
clawchief "clawhub inspect <slug>"

# Install into /root/clawchief/skills/<slug>
clawchief "cd /root/clawchief && clawhub install <slug>"

# List installed
clawchief "cd /root/clawchief && clawhub list"
```

After installing, **commit the new skill files to git** so the install is reproducible if you ever rebuild the droplet:

```bash
# On your laptop
scp -r root@<droplet-ip>:/root/clawchief/skills/<slug> skills/
scp root@<droplet-ip>:/root/clawchief/.clawhub/lock.json .clawhub/lock.json
git add skills/<slug> .clawhub/lock.json
git commit -m "feat: add <slug> skill via clawhub"
git push
clawchief restart
```

### Granola sync

The `granola` skill reads meetings from a local sync directory. The sync script reads auth from a Mac-style path (`~/Library/Application Support/Granola/supabase.json`) which we mirror on the droplet.

**One-time setup:**

```bash
# On your Mac (Granola must be installed and signed in)
scp "~/Library/Application Support/Granola/supabase.json" \
  root@<droplet-ip>:/root/Library/Application\ Support/Granola/supabase.json

# On the droplet
clawchief "python3 /root/clawchief/skills/granola/scripts/sync.py /root/granola-meetings"
```

**Re-sync** (run any time, or via cron):

```bash
clawchief "python3 /root/clawchief/skills/granola/scripts/sync.py /root/granola-meetings"
```

Synced meetings live at `/root/granola-meetings/<meeting-id>/{metadata.json,transcript.md,notes.md}`.

### Linear auth

```bash
# 1. Get a personal API key from https://linear.app/settings/account/security
# 2. Store it on the droplet (--plaintext because there's no system keyring)
clawchief "linear auth login --plaintext --key lin_api_..."
clawchief "linear auth whoami"   # verify
```

---

## The Policy Layer

Three files define how the agent behaves:

| File | Owns |
|---|---|
| `clawchief/priority-map.md` | WHO matters (tiered people list) and WHAT matters (P0-P3 programs) |
| `clawchief/auto-resolver.md` | WHEN to auto-resolve, WHEN to draft and ask, WHEN to escalate |
| `clawchief/TOOLS.md` | Environment specifics (your email, GitHub orgs, label scheme) |

**Edit these locally**, commit, push, then `clawchief pull && clawchief restart`. Don't edit on the droplet directly — drift between git and the live copy is hard to recover.

---

## Where Things Live (on the droplet)

| Path | What |
|---|---|
| `/root/clawchief/` | The repo (cloned from GitHub) |
| `/root/.openclaw/openclaw.json` | Main OpenClaw config (gateway, channels, model defaults) |
| `/root/.openclaw/agents/main/agent/auth-profiles.json` | Provider API keys (Anthropic, etc.) |
| `/root/.config/gws/credentials.json` | Google Workspace OAuth credentials |
| `/etc/environment` | `ANTHROPIC_API_KEY`, `GOOGLE_WORKSPACE_CLI_CREDENTIALS_FILE`, `PATH` |
| `/etc/systemd/system/clawchief.service` | systemd unit |
| `/var/log/clawchief.log` | Combined stdout/stderr from `start-prod.sh` |
| `/tmp/openclaw/openclaw-YYYY-MM-DD.log` | OpenClaw's own daily structured log |
| `/tmp/tapes.log` | Tapes proxy log |
| `/root/clawchief/Connections.csv` | LinkedIn connections export. Refreshed weekly by replacing the file at the staffchief repo root and `clawchief pull`. Read-only on the droplet — git pull will clobber any droplet edits. |
| `/root/clawchief/outreach/*.txt` | Plain-text exclusion lists for the followups digest, one LinkedIn URL per line. Append-only, version-controlled in the repo. |

---

## How It's Wired

```
systemd (clawchief.service)
  └─ bash scripts/start-prod.sh
       ├─ tapes serve --sqlite ~/.tapes/tapes.db   (background, in cgroup)
       └─ openclaw gateway --allow-unconfigured     (foreground, supervised)
            ├─ slack channel (socket mode)
            ├─ skills: gmail-triage, github-org-triage, ...
            └─ default model: anthropic/claude-opus-4-6
```

`Type=simple` + `Restart=on-failure`. Everything lives in the same cgroup so `systemctl stop clawchief` cleans up tapes too.

---

## Troubleshooting

### Gateway won't start

```bash
clawchief journal             # systemd journal — usually has the actual error
clawchief logs                # gateway stdout/stderr
clawchief "systemctl status clawchief"
```

Common causes:
- **`@slack/bolt` not found** → `clawchief "cd /usr/lib/node_modules/openclaw && npm install @slack/bolt"`
- **`Missing config. Run openclaw setup`** → already handled by `--allow-unconfigured` flag in start-prod.sh
- **Port 18789 in use** → stale gateway: `clawchief "pkill -9 -f openclaw-gateway && systemctl restart clawchief"`

### Slack bot not responding

1. **Is the gateway up?** `clawchief status` — should show `reachable Xms`
2. **Is socket mode connected?** `clawchief logs` and look for `[slack] socket mode connected`
3. **Did you pair the user?** Look for a `pairing code` line in the journal: `clawchief journal | grep -i pairing`. If there's a code, run `clawchief "openclaw pairing approve slack <CODE>"`.
4. **Can the bot send outbound?** `clawchief slack-test "ping"` — if this works but inbound doesn't, the issue is on the Slack manifest side (App Home → Messages Tab disabled, or event subscriptions misconfigured).
5. **Is the App Home Messages Tab on?** api.slack.com/apps/A0ARWFYEJBB → App Home → enable Messages Tab + "Allow users to send messages from the messages tab".

### Gmail / GitHub triage failing

```bash
clawchief "gws gmail +triage --max 1"     # verify gws auth works
clawchief "gh auth status"                 # verify gh is logged in
```

If `gws` fails with auth errors, re-export credentials from your laptop:

```bash
gws auth export --unmasked > /tmp/c.json
scp /tmp/c.json root@<droplet-ip>:/root/.config/gws/credentials.json
rm /tmp/c.json
clawchief restart
```

If `gh` fails, re-run `gh auth login` interactively on the droplet:

```bash
clawchief
# inside the SSH session:
gh auth login
exit
clawchief restart
```

### Anthropic 401 errors

Your API key in `/etc/environment` doesn't match what's in `auth-profiles.json`. Update both:

```bash
clawchief "sed -i 's|ANTHROPIC_API_KEY=.*|ANTHROPIC_API_KEY=\"<NEW_KEY>\"|' /etc/environment"
clawchief "openclaw models auth paste-token --provider anthropic"
clawchief restart
```

### Wrong default model

```bash
clawchief "openclaw config set agents.defaults.model anthropic/claude-opus-4-6"
clawchief restart
```

Available aliases:
- `anthropic/claude-opus-4-6` — most capable
- `anthropic/claude-sonnet-4-6` — balanced
- `anthropic/claude-haiku-4-5` — cheapest/fastest

### Still stuck

Drop into the box and poke around:

```bash
clawchief                     # interactive SSH
journalctl -u clawchief -n 200 --no-pager
tail -100 /var/log/clawchief.log
openclaw doctor               # opinionated health check
```

---

## Slack App Maintenance

The bot is built from [`slack-manifest.yaml`](./slack-manifest.yaml). To rebuild from scratch (lost workspace, new account, etc.):

1. Open https://api.slack.com/apps
2. **Create New App** → **From a manifest**
3. Pick the workspace
4. Switch to **YAML** tab → paste the contents of `slack-manifest.yaml`
5. **Install to Workspace** → copy the **Bot User OAuth Token** (`xoxb-...`) from OAuth & Permissions
6. **Basic Information** → **App-Level Tokens** → **Generate Token and Scopes** → add `connections:write` → copy the token (`xapp-...`)
7. Wire it up:
   ```bash
   clawchief "openclaw channels add --channel slack --bot-token <xoxb-...> --app-token <xapp-...>"
   clawchief restart
   ```
8. Re-pair yourself:
   ```bash
   clawchief journal | grep -i pairing       # find the new pairing code
   clawchief "openclaw pairing approve slack <CODE>"
   ```

### Rotating Slack tokens

If a token leaks:
- **Bot token** (`xoxb-`): api.slack.com/apps → clawchief → Install App → **Reinstall to Workspace**
- **App-level token** (`xapp-`): Basic Information → App-Level Tokens → delete the existing one → regenerate

Then re-run the `openclaw channels add` command above and `clawchief restart`.

---

## Local Development (stereOS)

If you want to iterate on skills or policy without touching the live droplet, use the stereOS VM path:

```bash
mb up                           # boots the VM defined in jcard.toml
mb ssh clawchief
bash /workspace/scripts/install.sh
bash /workspace/scripts/start.sh
```

Edits to `skills/`, `clawchief/*.md`, and `cron/jobs.json` propagate via the workspace mount. The VM dies with `mb down` — there's no persistence.

---

## Costs

| Component | Cost |
|---|---|
| DigitalOcean Droplet (1 vCPU / 2 GB) | $12/mo |
| Anthropic API usage | Variable |
| Slack | free |
| **Total** | ~$12/mo + API costs |
