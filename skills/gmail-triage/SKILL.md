---
name: gmail-triage
description: "Triage unread Gmail inbox: classify, label, archive, star, and draft replies per priority map."
version: 0.2.0
user-invocable: true
metadata:
  openclaw:
    emoji: "\U0001F4E8"
    requires:
      bins: ["gws"]
      env: ["ANTHROPIC_API_KEY"]
---

# Gmail Triage

Triage the principal's unread Gmail inbox using the priority map and auto-resolver.

## Prerequisites

- `gws` CLI authenticated: `gws gmail +triage` must return results
- Read `clawchief/priority-map.md` before processing any messages
- Read `clawchief/auto-resolver.md` for action routing

## Procedure

### 1. Fetch unread messages

```bash
gws gmail +triage --max 50
```

To filter by sender or query:
```bash
gws gmail +triage --query 'is:unread' --labels
```

### 2. Read individual messages

For each message that needs classification:
```bash
gws gmail +read --id <message-id> --headers
```

### 3. Classify each message

For each unread message:
1. Identify sender → match against priority map people tiers
2. Identify content signals → match against priority map programs
3. Assign urgency level (P0-P3)

### 4. Apply actions per auto-resolver

| Urgency | Action |
|---------|--------|
| P0 | Star + label `action-required` + draft reply if actionable |
| P1 | Label `action-required` or `fyi` based on content |
| P2 | Label `fyi` or archive |
| P3 | Archive immediately |

For labeling:
```bash
gws gmail users messages modify --params '{"userId": "me", "id": "<message-id>"}' --json '{"addLabelIds": ["LABEL_ID"]}'
```

For archiving (remove INBOX label):
```bash
gws gmail users messages modify --params '{"userId": "me", "id": "<message-id>"}' --json '{"removeLabelIds": ["INBOX"]}'
```

For starring:
```bash
gws gmail users messages modify --params '{"userId": "me", "id": "<message-id>"}' --json '{"addLabelIds": ["STARRED"]}'
```

For drafting a reply:
```bash
gws gmail +send --to <recipient> --subject "Re: <subject>" --body "<draft text>" --draft
```

### 5. Generate report

Write triage summary to `output/INBOX_REPORT.md`:

```markdown
# Inbox Triage Report — YYYY-MM-DD HH:MM

## Action Required (N messages)
- [sender] subject — reason flagged

## FYI (N messages)
- [sender] subject — labeled fyi

## Archived (N messages)
- [sender] subject — reason archived

## Drafts Created (N)
- [recipient] subject — draft summary
```

## Safety Rules

- NEVER send an email. Only draft using `--draft` flag.
- NEVER delete messages. Archive only (remove INBOX label).
- NEVER forward messages to external addresses.
- If `gws` auth fails, report the error and stop. Do not retry auth.
- If the user asks how to fix an auth failure and the error contains `invalid_rapt`, `invalid_grant`, or any "reauth related" phrase, point them at the **"RAPT Expiry Recovery"** section of `clawchief/TOOLS.md`. Do NOT tell them to run `gws auth login` on the droplet — the droplet has no browser and no OAuth client, so that command will always fail. Recovery always happens on the laptop: browser login → `gws auth export --unmasked` → scp to droplet → chmod 600.
