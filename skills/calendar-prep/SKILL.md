---
name: calendar-prep
description: "Morning calendar prep brief for bdougie. Surfaces today's meetings with linked Drive notes and, for investor/sales calls, deeper context (gmail threads, LinkedIn connections, Granola transcripts). Read-only — never modifies calendar."
version: 0.1.0
user-invocable: true
metadata:
  openclaw:
    emoji: "\U0001F5D3"
    requires:
      bins: ["gws", "jq", "python3"]
      env: ["ANTHROPIC_API_KEY"]
---

# Calendar Morning Prep

Generate a morning brief of today's meetings with surfaced prior notes, and — for investor/sales calls — deep-prep enrichment. Delivered once per weekday morning as a Slack DM via the clawchief bot.

## Prerequisites

- `gws` CLI authenticated against the principal's Google Workspace account. If auth fails with `invalid_rapt` / `invalid_grant`, follow the **RAPT Expiry Recovery** runbook in `clawchief/TOOLS.md` — see `auto-resolver.md` Safety Rails. Do NOT attempt to re-auth on the droplet.
- `clawchief/priority-map.md` **Calendar** section — read before classifying events.
- `clawchief/auto-resolver.md` — read for escalation rules.
- `/root/clawchief/Connections.csv` — bdougie's LinkedIn data export, refreshed weekly via the staffchief repo. Used for deep-prep enrichment. If missing or stale (>14 days), proceed without LinkedIn context. See `linkedin-followups` skill for the CSV format details.
- `/root/granola-meetings/` — Granola transcripts synced to droplet. Data may be stale (supabase tokens expire ~every 6h and require laptop-side refresh). Silently skip transcript surfacing when no match is found; do not block the brief on Granola availability.

## Procedure

### 1. Fetch today's events

Compute today's boundaries in the principal's local timezone (America/Los_Angeles):

```bash
TZ='America/Los_Angeles' date -d 'today 00:00' -Iseconds   # timeMin
TZ='America/Los_Angeles' date -d 'tomorrow 00:00' -Iseconds # timeMax
```

Fetch events from the primary calendar, expanding recurrences:

```bash
gws calendar events list \
  --calendarId primary \
  --timeMin "<timeMin>" \
  --timeMax "<timeMax>" \
  --singleEvents true \
  --orderBy startTime \
  --showDeleted false
```

Parse the returned `items[]` array. For each event, extract:

- `summary` (title)
- `start.dateTime` / `start.date`, `end.dateTime` / `end.date`
- `attendees[]` — each with `email`, `responseStatus`, `organizer`, `optional`, `self`
- `location`, `hangoutLink`, `conferenceData.entryPoints[]`
- `description`
- `attachments[]` — each with `fileId`, `title`, `mimeType`, `fileUrl`
- `recurringEventId`, `iCalUID`
- `htmlLink` (Calendar web URL for the event)

### 2. Apply skip-list filters

Drop events from the brief if ANY of these match (per `priority-map.md` Calendar → Skip list):

- Title matches skip-list keywords (all-hands, focus, lunch, ooo, etc.)
- The principal's own `responseStatus` is `declined`
- The principal is marked `optional` on the event

If after filtering the day has zero events, **skip the Slack message entirely** (no "nothing today" spam).

### 3. Classify each remaining event

Against `priority-map.md` Calendar rules, assign each event one of:

- `internal-sync` — all attendees on internal domain, routine cadence
- `internal-1:1` — two attendees, both internal
- `external-call` — has external attendee(s), no deep-prep trigger
- `deep-prep:investor` — matches investor signals (domain or title keyword)
- `deep-prep:sales` — matches sales/customer signals (domain or title keyword)
- `other` — fallback

Deep-prep classifications are mutually exclusive; if both investor and sales signals match, prefer whichever triggered first in the domain list, then title keywords in the order above.

### 4. Surface prior meeting notes

For every non-skip event, try to find a linked notes doc:

1. **Calendar attachments** — if `event.attachments[]` is non-empty, iterate each. For Google Docs MIME type (`application/vnd.google-apps.document`), fetch the body:

   ```bash
   gws docs documents get --documentId "<fileId>"
   ```

   Parse the response `body.content[]` to extract plain text.

2. **Description URL fallback** — if no attachments, regex the `description` field for Drive doc URLs:

   ```
   https://docs\.google\.com/document/d/([a-zA-Z0-9_-]+)
   ```

   Fetch each match via `gws docs documents get` as above.

For each doc found, extract:

- The **most recent "Action Items" / "TODO" / "Follow-ups"** heading and its body (usually at top or bottom). Look for headings matching `/action items|todos?|follow.?ups?/i`.
- The **last ~300 words** of the doc body as a fallback context window.

Surface these as bullet points in the brief, under the event card. Include a clickable link to the doc itself.

**Recurring events:** If the event has a `recurringEventId`, the attached doc is typically shared across the series — prior instances will have the same attachment. Use the current event's attachment(s); no need to walk back the series.

### 5. Deep-prep enrichment (only for `deep-prep:investor` and `deep-prep:sales`)

For each external attendee on a deep-prep event:

#### 5a. Recent gmail threads

```bash
gws gmail +triage --query "from:<attendee-email> OR to:<attendee-email>" --max 3
```

For each returned message, read headers to get subject + date. Surface the most recent 2 threads with date and subject line (no body — too noisy).

#### 5b. LinkedIn context (Connections.csv)

Scan the CSV for a match by email or by full name. The CSV has a 2–4 line preamble before the header — find the row starting with `First Name,` and treat it as the header. `Connected On` is formatted like `24 Apr 2026`.

```bash
python3 - <<'PY'
import csv
EMAIL = "<attendee-email>"      # may be empty
NAME  = "<displayName>"         # may be empty
with open("/root/clawchief/Connections.csv", newline="") as f:
    for line in f:
        if line.startswith("First Name,"):
            header = next(csv.reader([line]))
            break
    for r in csv.DictReader(f, fieldnames=header):
        em = (r.get("Email Address") or "").strip().lower()
        nm = f"{r.get('First Name','').strip()} {r.get('Last Name','').strip()}".strip()
        if (EMAIL and em == EMAIL.lower()) or (NAME and nm.lower() == NAME.lower()):
            print(f"{nm} — {r.get('Position','').strip()} at {r.get('Company','').strip()} — connected {r.get('Connected On','').strip()} — {r.get('URL','').strip()}")
            break
PY
```

If the attendee is in the CSV, surface: name, company, title, connection date, profile URL. If no match, skip this bullet silently.

Check CSV freshness — stat `/root/clawchief/Connections.csv` mtime. If older than 14 days, prepend a note to the deep-prep section: "_(LinkedIn CSV stale — re-export from LinkedIn and commit to staffchief)_".

#### 5c. Granola prior meetings

Search `/root/granola-meetings/*/metadata.json` for prior meetings with this attendee:

```bash
for f in /root/granola-meetings/*/metadata.json; do
  jq -e --arg email "<attendee-email>" \
    'select(.attendees[]?.email == $email) | {id: (input_filename | capture("(?<id>[a-f0-9-]+)/metadata").id), title, created_at}' \
    "$f" 2>/dev/null
done | jq -s 'sort_by(.created_at) | reverse | .[0]'
```

If a match exists, surface: date, title, and a short snippet from the corresponding `notes.md` (first 200 chars) if it exists. If no match, skip this bullet silently.

**Granola staleness:** Check mtime on the most recent file under `/root/granola-meetings/`. If older than 48h, prepend a note to the deep-prep section: "_(Granola data may be stale — open the Granola Mac app to refresh)_". Do not block the brief.

### 6. Format as Slack DM

One message, Slack mrkdwn format. Use the clawchief bot's DM channel for the principal.

```
🗓 *<Day> <Mon> <D>* — <N> meeting<s> · <total_duration>

*<H:MM AM/PM> — <title>* (<duration> · <classification>)
📄 <doc_url|doc title>
  • <action item 1>
  • <action item 2>
⚡ *Deep prep*  ← only if deep-prep classified
🔗 <LinkedIn context line>
📧 <recent thread date>: <subject>
💬 <prior Granola date>: <title>

---

*<H:MM AM/PM> — <title>* ...
```

Rules:
- Use Slack `*bold*` (single asterisks), `<url|text>` links, `---` horizontal dividers between events
- Event time in principal's local timezone (America/Los_Angeles)
- Classification shown compactly: `internal`, `1:1`, `external`, `investor`, `sales`
- `⚡ Deep prep` header only appears on deep-prep events
- If a section (LinkedIn / gmail / Granola) has no data, omit it — do not render empty bullets
- If an event has no prior notes and is not deep-prep, show just the header line with classification, nothing under it

### 7. Send

Deliver via the clawchief Slack bot as a single DM to `user:YOUR_SLACK_MEMBER_ID`. The cron job's `delivery` block handles the actual post — this skill just produces the message body.

## Safety Rules

- **READ-ONLY skill.** Never call `gws calendar events insert`, `update`, `delete`, `patch`, or `import`. Never decline, accept, tentative, or modify any event. Never create events. Never send invites or email replies.
- Never share event contents, attendee emails, or notes with any party other than the principal via the configured Slack DM channel.
- If `gws` auth fails (any error containing `invalid_rapt`, `invalid_grant`, or "reauth related"), stop immediately and point the principal at the **RAPT Expiry Recovery** runbook in `clawchief/TOOLS.md`. Do NOT suggest running `gws auth login` on the droplet. See `auto-resolver.md` Safety Rails.
- Never include raw email bodies in the brief — subject lines and dates only. Keep deep-prep bullets to one line each.
- If the priority-map Calendar section has not been configured (all placeholder comments, no real domains), classify everything as `external-call` or `internal-sync` based on attendee domain heuristics only, and include a one-line footer in the brief noting that priority-map Calendar section is empty so deep-prep classification is limited.
- If the principal has any event tagged private (`visibility: private` and the current user is not the organizer), omit the title and attendees from the brief — show only "_(private event, <duration>)_".

## Cron Entry

Registered in `cron/jobs.json`:

```json
{
  "name": "Calendar morning prep",
  "schedule": { "expr": "7 8 * * 1-5", "tz": "America/Los_Angeles" },
  "timeout": 600,
  "delivery": {
    "mode": "announce",
    "channel": "slack",
    "to": "user:YOUR_SLACK_MEMBER_ID"
  },
  "payload": {
    "message": "Run calendar-prep skill. Send morning brief to bdougie via clawchief Slack DM. If no meetings today (after skip-list filtering), skip the message entirely — no 'nothing today' spam."
  }
}
```

8:07 AM PT weekdays — lands before the 8:30 Gmail triage sweep so the brief is seen before inbox noise.
