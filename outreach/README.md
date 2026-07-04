# Outreach lists

Plain-text exclusion lists for the `linkedin-followups` skill. Each file is one **LinkedIn profile URL per line** — anyone listed here is treated as already contacted and won't be re-surfaced in the weekly digest.

The lists name real people, so `outreach/*.txt` is **gitignored** — they live only on the laptop and the droplet, never in the repo (same treatment as `Connections.csv`).

| File | Purpose |
|---|---|
| `<slug>.txt` | One list per campaign, e.g. `demo.txt` for connections already invited to a demo |

## Adding someone

When you message a connection, append their LinkedIn URL to the relevant file, then copy the lists to the droplet. Order doesn't matter, blank lines and `#` comments are ignored by the skill.

```
echo 'https://www.linkedin.com/in/example' >> outreach/demo.txt
scp outreach/*.txt "$CLAWCHIEF_HOST:/root/clawchief/outreach/"
```

clawchief itself can also do this on request — DM it "log <url> to demo outreach" and it'll append on the droplet; mirror it back with `scp "$CLAWCHIEF_HOST:/root/clawchief/outreach/*.txt" outreach/`.

## Adding a new list

Create a new `outreach/<slug>.txt`, seed it with URLs, and add the slug to the **Known lists** section in `skills/linkedin-followups/SKILL.md`.
