---
name: hn-research
description: "Monitor Hacker News for interesting articles and discussions. Use for the recurring HN scan cron job or ad-hoc research. Writes findings to research/hn-log.md."
---

# Hacker News Research

Scan Hacker News for articles and discussions relevant to bdougie's interests.

## When to Use

- Recurring cron job (every 3 hours)
- Ad-hoc "check HN for X" requests
- Daily digest compilation

## Workflow

### 1. Load the Watchlist

Read `~/.openclaw/workspace/research/hn-watchlist.md` for:
- High priority keywords (always surface)
- Medium priority keywords (surface if interesting)
- Context keywords (personal relevance)
- Ignore patterns

### 2. Fetch HN Front Page

Use the HN API or web fetch:

```bash
# Top stories (IDs)
curl -s "https://hacker-news.firebaseio.com/v0/topstories.json" | jq '.[0:30]'

# Show HN stories
curl -s "https://hacker-news.firebaseio.com/v0/showstories.json" | jq '.[0:20]'

# Individual story
curl -s "https://hacker-news.firebaseio.com/v0/item/{id}.json"
```

Or use web_fetch on:
- `https://news.ycombinator.com/news` (front page)
- `https://news.ycombinator.com/show` (Show HN)

### 3. Filter for Relevance

For each story, check:
- Does the title match any watchlist keywords?
- Is it a Show HN with relevant tech?
- Does it have high engagement (100+ points, 50+ comments)?

Score:
- High priority keyword match → include
- Medium priority + high engagement → include
- Context keyword match → always include
- No match + low engagement → skip

### 4. Append to Log

Prepend findings to `~/.openclaw/workspace/research/hn-log.md`:

```markdown
## 2026-04-08 14:00 UTC

### [Title of Article](https://news.ycombinator.com/item?id=XXX)
- **Points:** 234 | **Comments:** 89
- **Why relevant:** matches "AI code review"
- **Quick take:** One-sentence summary of why it matters

### [Another Article](...)
...

---
```

### 5. Avoid Duplicates

Before adding, check if the HN item ID already exists in the log. Skip if already logged.

## Output Rules

- Keep entries concise (2-4 lines each)
- Include the HN discussion link, not just the article
- Add a "why relevant" tag so daily digest knows the priority
- If nothing relevant found, append a short "No notable items" entry

## Links Are Mandatory in User-Visible Output

**CRITICAL:** Any HN content that reaches a human — daily digest, scan status update, ad-hoc reply, or any message posted via the clawchief Slack bot — MUST include a clickable link for every story. This applies even when the cron job is configured with `delivery: none`: your conversational response still ends up in Slack, so every item needs a link.

Format per channel:
- **Slack** (`clawchief` bot, DMs, channels): `*<https://news.ycombinator.com/item?id=XXX|Title>*` — use Slack mrkdwn, single asterisks for bold, `<url|text>` for links. If the story has a direct article URL, include it too: `*<https://news.ycombinator.com/item?id=XXX|Title>* (<https://article.url|article>)`.
- **Markdown files** (hn-log.md, reports): `### [Title](https://news.ycombinator.com/item?id=XXX)`.
- **Plain chat / CLI**: include the raw HN URL after the title.

Never ship an HN summary — scan report, digest, or reply — that lacks per-item links. The user should never have to ask a follow-up to get the link. If you're listing stories, you're linking to them.

## Daily Digest (Separate Job)

The daily digest job reads `hn-log.md`, extracts the last 24 hours of entries, summarizes the top 3-5 items, and sends ONE DM to bdougie via the clawchief Slack bot.

Format for Slack:
```
📰 *HN Daily Digest* — April 8, 2026

1. *<link|Title>* (234 pts, 89 comments)
   Quick take on why this matters.

2. *<link|Title>* (156 pts, 42 comments)
   Quick take.

3. *<link|Title>* (98 pts, 31 comments)
   Quick take.

Full log: research/hn-log.md
```

Note: Slack uses `*bold*` (single asterisks) and `<url|text>` links, not Markdown. Adjust formatting accordingly.

If nothing notable in 24 hours, skip the Slack message entirely (no "nothing today" spam).
