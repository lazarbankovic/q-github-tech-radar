# tech-radar

Daily [github-discovery](https://github.com/alloevil/github-discovery) picks, classified onto a
Thoughtworks-style Technology Radar by Claude, shown as a rotating QML dashboard.

```mermaid
flowchart LR
  D[github-discovery JSON] --> B[backend/classify.py]
  G[GitHub metadata, README, releases] --> B
  B <-->|claude -p| C[Claude Sonnet]
  B --> J[data/radar-latest.json]
  J --> Q[QML dashboard]
```

## Screens

Rotating every 20 s.

**Radar**: all repos as blips. Hover for details; click to open in Top Picks.

![Radar](docs/screenshots/radar.png)

**Ranking**: top 10 by discovery score.

![Ranking](docs/screenshots/ranking.png)

**Top Picks**: one project per visit, cycling through the top 10.

![Top Picks](docs/screenshots/top-picks.png)

## Run

```bash
nix run .#classify   # newest discovery file -> data/radar-latest.json
nix run .#gui        # ←/→ switch, Space pause, F fullscreen, Q quit
```

Requires a logged-in `claude` CLI. Set `GITHUB_TOKEN` to lift GitHub's 60 requests/hour limit.

## Classification

| Field | Values |
|---|---|
| Quadrant | Techniques, Tools, Platforms, Languages & Frameworks |
| Ring | Adopt, Trial, Assess, Hold |
| Position in ring | Confidence; closer to the centre = more confident |
| Domain | Free-text field label (not a Thoughtworks category) |

Definitions are quoted from Thoughtworks in `backend/definitions.py`. Every placement is a model
judgment from public evidence, not production experience.
