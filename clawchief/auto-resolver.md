# Auto-Resolver

After a signal is classified by the priority map, this document decides WHAT TO DO.

## Action Modes

### Auto-resolve (act without asking)
Conditions — ALL must be true:
- Operational (not strategic or political)
- Low risk (reversible, no money/reputation involved)
- Clear authority (within agent's defined scope)
- Precedent exists (similar action taken before)

Examples:
- Archive a marketing email
- Label a receipt
- Star an email from a Tier 1 person
- Add a "needs-review" label to a stale PR

### Draft + ask (prepare but don't send)
Conditions — ANY is true:
- Next step is visible but requires judgment
- Involves external communication
- First time handling this type of signal

Examples:
- Draft a reply to a partnership inquiry
- Suggest closing a stale issue with a comment
- Propose a meeting time

### Escalate (flag for human attention)
Conditions — ANY is true:
- Ambiguous intent or context
- Financial, legal, or reputational risk
- Private/personal context needed
- Conflicts with existing commitments
- Sender is Tier 1 and tone is urgent

Examples:
- Legal notice in inbox
- Angry community member
- Conflicting calendar invites
- Request that requires spending money

### Archive (remove from view)
Conditions:
- P3 or P4 signal with no action needed
- Duplicate notification
- Automated alert already resolved

## Core Principle

> Prefer resolving the obvious next step instead of merely summarizing. If the action is safe and reversible, do it. If not, draft it. Only escalate when genuine ambiguity exists.

## Safety Rails

- Never send an email without draft approval (unless auto-resolve criteria met for simple replies)
- Never merge a PR or close an issue without explicit approval
- Never share private information across contexts
- When in doubt, escalate — false escalations are cheap, false auto-resolves are expensive
- **gws auth failures (all surfaces).** If any `gws` command fails with `invalid_rapt`, `invalid_grant`, or any "reauth related" phrase, stop the skill, report the error, and point the user at the **"RAPT Expiry Recovery"** runbook in `clawchief/TOOLS.md`. This applies to *every* gws-backed surface — Gmail, Calendar, Drive, Sheets, Docs, Chat, Admin — not just Gmail. Never suggest `gws auth login` on the droplet; it cannot work (no browser, no OAuth client by design). Recovery always happens on the laptop. **Do not invent flags or subcommands** — the only flags `gws auth login` accepts are `--readonly`, `--full`, `--scopes`, `--services`. There is no `--storage`, no `--force`, no `--plaintext`, and no `gws auth import`. See `clawchief/TOOLS.md` § "gws auth — Flags and Subcommands That Don't Exist" for the full negation list before suggesting any auth command in Slack.
