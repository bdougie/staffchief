---
name: linkedin-followups
description: "Surface recent LinkedIn connections worth following up with, from the Connections.csv file at the repo root. Excludes anyone already contacted via outreach/*.txt lists. Use for a weekly digest or ad-hoc 'who should I reach out to?' questions in Slack."
---

# LinkedIn Followups

Identify new LinkedIn connections worth a personal follow-up by reading `Connections.csv` and filtering out anyone already on an outreach list.

## Data sources

- **Connections CSV:** `/root/clawchief/Connections.csv` — bdougie's LinkedIn data export, refreshed weekly from the laptop via `clawchief connections-sync` (the CSV is gitignored, never committed).
- **Outreach exclusion lists:** `/root/clawchief/outreach/*.txt` — one LinkedIn URL per line, one file per outreach campaign. Gitignored (they name real people); synced between laptop and droplet via scp.
- **Access:** Read-only. Never modify the CSV or the outreach files on the droplet outside of an explicit `log <url> to <list>` request from bdougie (which appends to the droplet copy only).

### CSV format

LinkedIn's export has a 2–4 line preamble before the header row. Don't assume the header is on line 1 — find the line that starts with `First Name,` and treat everything after it as data.

Header columns (current export):

```
First Name, Last Name, URL, Email Address, Company, Position, Connected On
```

`Connected On` is formatted like `24 Apr 2026` (day month-abbrev year), **not** ISO. Parse with `%d %b %Y`.

### Freshness check

Always check how old the CSV is before reporting. A stale file means the digest will miss recent connections.

```bash
# Days since last CSV update
python3 -c "import os, time; print(int((time.time() - os.path.getmtime('/root/clawchief/Connections.csv')) / 86400))"
```

Rules:

- **≤ 7 days old:** proceed silently
- **8–14 days old:** include a one-line warning at the top: `_Connections.csv is N days old — re-export from LinkedIn and run clawchief connections-sync when you get a chance._`
- **> 14 days old:** lead with the warning, still run the query so the digest isn't empty

## Known outreach lists

One file per campaign at `outreach/<slug>.txt` (e.g. `outreach/demo.txt` — already invited to a demo). See `outreach/README.md` for the current lists.

Anyone whose LinkedIn URL appears in any `outreach/*.txt` file has already been contacted — don't re-surface them.

## Workflow

### 1. Decide the window

- Weekly digest (cron): last 7 days
- Ad-hoc query: whatever the user asks for (default: last 7 days)

### 2. Filter the CSV

Run this from the droplet. It finds the header, parses dates, filters by the window, and excludes anyone whose URL appears in any `outreach/*.txt` file:

```bash
python3 - <<'PY'
import csv, glob, os, sys
from datetime import datetime, timedelta

CSV  = "/root/clawchief/Connections.csv"
DAYS = 7  # adjust per request

excluded = set()
for path in glob.glob("/root/clawchief/outreach/*.txt"):
    with open(path) as f:
        for line in f:
            url = line.strip()
            if url and not url.startswith("#"):
                excluded.add(url.rstrip("/"))

cutoff = datetime.now().date() - timedelta(days=DAYS)

with open(CSV, newline="") as f:
    # skip preamble until we see the header row
    for line in f:
        if line.startswith("First Name,"):
            header = next(csv.reader([line]))
            break
    rows = list(csv.DictReader(f, fieldnames=header))

hits = []
for r in rows:
    raw = (r.get("Connected On") or "").strip()
    if not raw:
        continue
    try:
        d = datetime.strptime(raw, "%d %b %Y").date()
    except ValueError:
        continue
    if d < cutoff:
        continue
    url = (r.get("URL") or "").strip().rstrip("/")
    if url in excluded:
        continue
    hits.append({
        "first":   r.get("First Name", "").strip(),
        "last":    r.get("Last Name", "").strip(),
        "company": (r.get("Company") or "").strip(),
        "title":   (r.get("Position") or "").strip(),
        "url":     url,
        "date":    d.isoformat(),
    })

hits.sort(key=lambda x: (x["date"], x["last"]), reverse=True)
import json; json.dump(hits, sys.stdout, indent=2)
PY
```

### 3. Classify + rank

For each hit, look at `company` and `title`:

- **High signal** — title contains any of: `Founder`, `CEO`, `CTO`, `VP`, `Head of`, `Director of Engineering`, `Principal`, `Staff`
- **Tech signal** — company/title mentions: `AI`, `ML`, `DevRel`, `Developer`, `Open Source`, `Platform`, `Infra`
- **Ecosystem match** — companies in bdougie's orbit: `GitHub`, `Vercel`, `Netlify`, `Supabase`, `Anthropic`, `OpenAI`, `Cloudflare`, `Linear`, `Figma`, `Slack`, `Replit`, `Stripe`, `Notion`, `Railway`, `Fly.io`, `Retool`

If the signal is clearly off-topic (recruiters spamming, unrelated industries), skip them rather than including with a weak "why".

### 4. Deliver

**Slack DM format** (use Slack mrkdwn, not Markdown):

```
👋 *LinkedIn follow-ups* — N new connections this week

1. *First Last* — Title at Company
   <linkedin_url|LinkedIn> • connected 2026-04-24
   _Why:_ one-line reason they're worth a message

2. *First Last* — Title at Company
   ...

_Already reached out? DM clawchief "log <url> to <list> outreach" or append the URL to the right file in outreach/._
```

Keep entries to 4–8. If there are more, pick the strongest signals and note "+N more in last 7 days" at the bottom.

If there are zero new connections worth surfacing, skip the message entirely — no "nothing this week" spam.

## Logging outreach

When bdougie says "log `<url>` to `<list>` outreach" (e.g. "log https://linkedin.com/in/foo to demo outreach"), append the URL to `/root/clawchief/outreach/<list>.txt`:

```bash
LIST=demo
URL=https://www.linkedin.com/in/foo
echo "$URL" >> "/root/clawchief/outreach/${LIST}.txt"
```

Outreach lists are gitignored (they name real people), so the append stays on the droplet — never commit or push them. Confirm the append back to bdougie and remind him to mirror it on the laptop:

```bash
scp "$CLAWCHIEF_HOST:/root/clawchief/outreach/*.txt" outreach/
```

If the URL was already in the file, say so and skip the append.

## Ad-hoc queries

The user can ask things like:

- "Any new connections at AI companies this month?" → run the query with `DAYS = 30` and post-filter for AI-ish keywords in `company`/`title`
- "What VPs of Engineering have I connected with recently?" → post-filter `title` for `VP` + `Engineering`
- "New founders in my network?" → post-filter `title` for `Founder`/`CEO`/`Co-founder`

Always start with the CSV scan, then summarize the results conversationally.

## Safety rules

- **Read-only on the CSV.** Never modify `Connections.csv` on the droplet — bdougie maintains it from the laptop. The next `clawchief pull` would clobber any droplet edits anyway.
- **Append-only on outreach files.** Only modify `outreach/*.txt` in response to an explicit `log <url> to <list>` request. The lists are gitignored — never commit or push them.
- **Don't spam LinkedIn.** This skill surfaces people to reach out to — it doesn't send messages automatically.
- **Respect privacy.** The CSV may contain emails. Don't paste emails or other PII into public Slack channels. DM only.
- **Stale data warning.** The CSV is only as fresh as bdougie's last LinkedIn export. If the user asks "who did I connect with today?" and the data doesn't reflect it, mention that the CSV may need refreshing.
