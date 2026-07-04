# Tools & Environment

## Principal

- **Name:** Brian Douglas (bdougie)
- **Timezone:** America/Los_Angeles
- **Primary email:** <!-- bdougie's primary email -->

## GitHub

- **Orgs to triage:** papercomputeco
- **CLI:** `gh` (authenticated via `gh auth login`)
- **Default review window:** 7 days (PRs older than this are flagged stale)
- **Blocked issue signals:** "blocked" label, no assignee + no activity 14d

## Google Workspace

- **CLI:** `gws` (Google Workspace CLI — https://github.com/googleworkspace/cli)
- **Auth:** OAuth via `gws auth login` (see setup guide below)
- **Accounts:** <!-- list accounts to triage -->
- **Archive rules:** See priority-map.md P3/P4
- **Label scheme:**
  - `receipts` — purchase confirmations
  - `action-required` — needs human response
  - `fyi` — informational, no action needed

### gws Setup

1. Install: `npm install -g @googleworkspace/cli`
2. If you have `gcloud` CLI: `gws auth setup` (creates project + enables APIs)
3. Otherwise, manual OAuth setup:
   - Create project at https://console.cloud.google.com/projectcreate
   - Enable Gmail API
   - Configure OAuth consent screen (External, add your email as test user)
   - Create Desktop app OAuth credentials
   - Download JSON to `~/.config/gws/client_secret.json`
4. Login: `gws auth login`
5. Verify: `gws gmail +triage --max 1`

### Headless/Droplet Auth

For the production droplet (no browser):
1. On your local machine (has browser): `gws auth export --unmasked > credentials.json`
2. SCP to droplet: `scp credentials.json root@<DROPLET_IP>:~/.config/gws/credentials.json`
3. On droplet: `export GOOGLE_WORKSPACE_CLI_CREDENTIALS_FILE=~/.config/gws/credentials.json`
4. Verify: `gws gmail +triage --max 1`

### gws auth — Flags and Subcommands That Don't Exist

Before suggesting any `gws auth` command, verify it's real. The clawchief agent has hallucinated all of these in Slack threads — do not repeat them:

| Hallucinated | Reality |
|--------------|---------|
| `gws auth login --storage plaintext` | No `--storage` flag exists. gws **always** stores credentials encrypted at `~/.config/gws/credentials.enc`. For a plaintext export use `gws auth export --unmasked > creds.json` (a separate command, after login). |
| `gws auth login --force` | No `--force` flag. The equivalent is `gws auth logout && gws auth login`. The clawchief shell wrapper translates this automatically. |
| `gws auth login --plaintext` / `--no-keyring` / `--insecure` | None of these exist. To run gws without the OS keyring, set the env var `GOOGLE_WORKSPACE_CLI_KEYRING_BACKEND=file` (this is what the droplet does). |
| `gws auth import` | No such subcommand. To transfer credentials laptop → droplet: `gws auth export --unmasked > /tmp/creds.json` then `scp` then `chmod 600`. |
| Copying `client_secret.json` to the droplet | Not needed. The droplet consumes the **decrypted credentials** (`credentials.json`), not the OAuth client config. The OAuth flow only runs on the laptop. |

The actual flags `gws auth login` accepts: `--readonly`, `--full`, `--scopes <list>`, `--services <list>`, `-h`. That's it. If you can't find a flag in `gws auth login --help`, do not invent one — fall back to the RAPT Expiry Recovery runbook below.

### RAPT Expiry Recovery

Google Workspace refresh tokens are gated by a Reauth Policy Token (RAPT) that expires periodically — typically every few months, sooner if the Workspace admin enforces a stricter policy. When it expires, the droplet's gws errors with `invalid_grant: reauth related error (invalid_rapt)` and all Gmail / Calendar / Drive / Sheets calls fail at the token layer.

**RAPT can only be refreshed by an interactive browser login with password + 2FA.** The droplet has no browser and no OAuth client (see "Why Not On The Droplet" below), so recovery always happens from the laptop:

1. On your **laptop** (has browser + gws installed): `gws auth login` — browser opens, sign in with 2FA, RAPT refreshes.
2. Verify the refresh worked: `gws auth status | grep token_valid` → must show `"token_valid": true`. If still false, the browser step didn't complete.
3. Export the fresh credentials with restrictive perms: `umask 077 && gws auth export --unmasked > /tmp/gws-creds.json`.
4. Ship to droplet: `scp /tmp/gws-creds.json root@<DROPLET_IP>:/root/.config/gws/credentials.json`.
5. Lock perms on the droplet side (scp may not preserve 0600): `ssh root@<DROPLET_IP> "chmod 600 /root/.config/gws/credentials.json"`.
6. Delete the local temp: `rm /tmp/gws-creds.json`.
7. Verify the droplet is healthy: `clawchief "gws gmail +triage --max 1"` — should return messages, not an auth error.

No service restart needed. clawchief's gws re-reads `/root/.config/gws/credentials.json` on the next invocation — the cron sweeps will pick up the fresh creds automatically.

#### Why Not On The Droplet

**Do not suggest running `gws auth login` on the droplet itself.** It cannot work and will mislead users. Two independent reasons:

1. `scripts/install-droplet.sh` deliberately does not install `gcloud` CLI or provision a Google Cloud OAuth client on the droplet. `gws auth login` on the droplet fails with "No OAuth client configured" / "gcloud CLI not found" — these are the intended failure modes, not a configuration bug.
2. Even with an OAuth client, `gws auth login` requires a browser to complete the OAuth consent and 2FA flow. The droplet is a headless Ubuntu box.

The droplet **consumes** exported credentials from the laptop; it does not **mint** them. Treat the droplet's `/root/.config/gws/credentials.json` as a scp'd artifact whose entire refresh cycle lives on the laptop.

## Secrets (env vars, never in files)

- `ANTHROPIC_API_KEY` — Claude API access
- `GH_TOKEN` — GitHub API (fallback if gh auth unavailable in VM)
- `GOOGLE_WORKSPACE_CLI_CREDENTIALS_FILE` — gws OAuth credentials path (droplet only)
