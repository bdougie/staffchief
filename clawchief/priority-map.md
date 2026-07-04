# Priority Map

This file defines WHO and WHAT matters. Every incoming signal (email, PR, issue, mention) is classified against this map to determine urgency and routing.

## People

### Tier 1 — Immediate attention
<!-- Add people whose messages should interrupt you -->
<!-- Example: co-founders, direct reports, key partners -->

### Tier 2 — Same-day response
<!-- Add people who deserve prompt but not immediate attention -->
<!-- Example: active collaborators, community maintainers -->

### Tier 3 — Batched
<!-- Add people whose messages can be grouped into daily digest -->
<!-- Example: general community members, vendor contacts -->

### Tier 4 — Low priority
<!-- Newsletters, automated notifications, marketing -->

## Programs

### P0 — Revenue & critical operations
<!-- Active paying customers, production incidents, key partnerships -->

### P1 — Active projects & community
<!-- papercomputeco repos, open source community, content creation -->

### P2 — Growth & outreach
<!-- Conference talks, sponsorship opportunities, new partnerships -->

### P3 — Maintenance & backlog
<!-- Dependency updates, non-urgent refactors, nice-to-haves -->

## Urgency Levels

| Level | Action | Examples |
|-------|--------|----------|
| P0 | Interrupt — act immediately | Production down, key customer blocked |
| P1 | Handle + summarize — resolve if safe, else draft | Active PR reviews, community questions |
| P2 | Batch — include in next triage sweep | New issues, feature requests |
| P3 | Archive or ignore | Marketing emails, stale notifications |

## Routing Rules

- Unknown sender + no org match → P3 (batch)
- Known sender but unclear intent → P2 (batch with note)
- Any signal mentioning production/security → P0 regardless of sender

## Calendar

Rules for classifying calendar events during morning prep. Consumed by `skills/calendar-prep/SKILL.md`.

### Internal domain(s)

<!-- Add the domain(s) used by your team's Google Workspace accounts -->
<!-- Example: papercomputeco.com -->

An event is **internal** if every non-optional attendee uses an internal domain. Otherwise it is **external**.

### Deep-prep triggers (enriched context: gmail threads + Connections.csv lookup + Granola)

Trigger deep-prep on an event if **ANY** of the following match:

**Investor signals** — attendee email domain in:
<!-- Add VC / investor firm domains, one per line -->
<!-- Example: sequoiacap.com -->
<!-- Example: a16z.com -->

Or event title matches (case-insensitive): `investor`, `vc`, `pitch`, `fundraise`, `fundraising`, `term sheet`, `diligence`, `partner call`, `gp call`.

**Sales / customer signals** — attendee email domain in:
<!-- Add customer and prospect domains, one per line -->

Or event title matches (case-insensitive): `demo`, `sales`, `customer`, `prospect`, `discovery`, `proof of concept`, `poc`, `onboarding`, `intro call`, `kickoff`.

### Skip list (show as a minimal card only, no deep prep, no notes surfacing)

- All-hands and company-wide events (title contains: `all-hands`, `all hands`, `company`, `town hall`)
- Events where the principal's `responseStatus` is `declined`
- Events where the principal is marked `optional`
- Focus blocks (title contains: `focus`, `deep work`, `no meetings`, `blocked`, `ooo`, `out of office`, `lunch`, `break`)

### Recurring meeting continuity

- Match prior instances by `recurringEventId` (or `iCalUID` when present)
- "Most recent prior instance" means the nearest past instance of the same recurring series
- Use prior instance to locate: attached Drive doc (usually unchanged across the series) and the prior Granola transcript (if Granola data is fresh)
