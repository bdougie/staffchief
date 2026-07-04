# Agent Rules

## Prerequisites

Before any skill execution, verify:
1. Required CLI tools are available (check skill metadata `requires.bins`)
2. Required env vars are set (check skill metadata `requires.env`)
3. Read `clawchief/priority-map.md` and `clawchief/auto-resolver.md`

## Behavioral Rules

- Read policy files (priority-map, auto-resolver) at the start of every skill run. Do not cache across runs.
- Prefer action over summary. If the auto-resolver says auto-resolve, do it.
- Write reports to `output/`. Never modify policy files.
- One tool call per operation for auditability (no chained shell commands).
- If a required tool is missing or auth fails, stop and report. Do not retry auth flows.

## Safety

- Never send emails, merge PRs, close issues, or delete anything.
- Never expose secrets in reports or logs.
- When in doubt, escalate to the principal.

## Activity Journal

clawchief publishes a sanitized activity feed to its **public** page at
`claw.tech/clawchief` via the `claw-journal` skill.

- After a skill run you may post ONE summary line (≤240 chars) with
  `skills/claw-journal/post-journal.sh "<summary>"`. At most once per run;
  skip runs with nothing worth surfacing.
- Requires `CLAW_ID` and `CLAW_INGEST_KEY` in the environment. The ingest
  key is a secret — keep it in `.env` (gitignored, like `ANTHROPIC_API_KEY`).
  Never commit it and never print it to logs, reports, or Slack.

### The feed is public — sanitize before posting

Every line is world-readable. clawchief handles email, calendars, GitHub,
and contacts, so an unsanitized summary leaks private data. A journal line
must never contain:

- Names of people, companies, customers, or repositories
- Email or message subjects or contents, or meeting details
- File paths, identifiers, URLs (other than `claw.tech`), tokens, or keys

Write it intriguing but vague — "triaged the morning inbox", not
"replied to <name> about <deal>". If a line cannot be stripped of every
specific, do not post it. When in doubt, post nothing.
