---
name: github-org-triage
description: "Triage a GitHub org: flag stale PRs, blocked issues, review bottlenecks, and release risk."
version: 0.1.0
user-invocable: true
metadata:
  openclaw:
    emoji: "\U0001F419"
    requires:
      bins: ["gh"]
      env: ["ANTHROPIC_API_KEY"]
---

# GitHub Org Triage

Scan a GitHub organization for items needing attention.

## Usage

```
/github-org-triage <org-name>
```

Default org: `papercomputeco` (from TOOLS.md)

## Prerequisites

- `gh` CLI authenticated: `gh auth status` must show logged in
- Read `clawchief/priority-map.md` for program priorities
- Read `clawchief/auto-resolver.md` for action routing

## Procedure

### 1. Scan open PRs

```bash
gh pr list --org <org> --state open --json number,title,author,createdAt,reviewDecision,isDraft,repository --limit 100
```

Flag as stale if:
- Open > 7 days with no review decision
- Review requested but no response > 3 days
- Draft PR with no activity > 14 days

### 2. Scan open issues

```bash
gh issue list --org <org> --state open --json number,title,assignees,labels,createdAt,repository --limit 100
```

Flag as blocked if:
- Has "blocked" label
- No assignee + no activity > 14 days
- Bug label + P0/P1 program match from priority map

### 3. Check recent CI failures

```bash
gh run list --org <org> --status failure --limit 20 --json databaseId,name,conclusion,headBranch,repository
```

### 4. Generate report

Write to `output/ORG_TRIAGE_REPORT.md`:

```markdown
# Org Triage Report — <org> — YYYY-MM-DD HH:MM

## Stale PRs (N)
- repo#number — title — author — days open — status

## Blocked Issues (N)
- repo#number — title — reason flagged

## CI Failures (N)
- repo — branch — workflow — failure reason

## Summary
- Total open PRs: N
- Needing review: N
- Stale: N
- Blocked issues: N
- Failing CI runs: N
```

## Safety Rules

- NEVER merge, close, or modify PRs or issues.
- NEVER push code or create branches.
- Read-only operations only. Report findings.
- If `gh` auth fails, report the error and stop.
