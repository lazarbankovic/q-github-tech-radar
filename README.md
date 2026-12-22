# Github discovery radar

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

## Requirements

- Nix with flakes (provides Python 3 and Qt 6)
- [Claude Code](https://docs.claude.com/en/docs/claude-code) CLI, logged in (`claude /login`). It
  handles authentication, so no API key is read or stored.
- A clone of [github-discovery](https://github.com/alloevil/github-discovery). Its default report
  has 10 repos; for 50, set `TOP_N = 50` and `DEEP_CHECK_TOP_K = 50` in its `scripts/config.py`.

## Build

```bash
nix build .#gui        # ./result/bin/tech-radar-gui
nix build .#classify   # ./result/bin/tech-radar-classify
nix develop            # shell with python3, qml and the Qt variables below
```

## Run

From the repository root:

```bash
(cd ~/code/github-discovery && python3 scripts/main.py)   # 1. discovery report
nix run .#classify                                        # 2. classify -> data/radar-latest.json
nix run .#gui                                             # 3. dashboard
```

Dashboard keys: `←`/`→` switch screen, `Space` pause, `F` fullscreen, `Q` quit. The dashboard
re-reads `data/radar-latest.json` every 60 s, so steps 1–2 can run on a timer.

| `classify` option | Default |
|---|---|
| `--discovery-dir` | `~/code/github-discovery/data` |
| `--date YYYY-MM-DD` | newest discovery file |
| `--out` | `data/` in this repository |
| `--limit` | `50` |
| `--model` | `$RADAR_MODEL`, else `claude-sonnet-5-6` |
| `--jobs` | `4` parallel classifications |
| `--force` | off; re-classify even if cached |

## Environment

All optional.

| Variable | Used by | Purpose |
|---|---|---|
| `GITHUB_TOKEN` | classify | Raises the GitHub API limit from 60 to 5000 requests/hour. Without it, running right after github-discovery leaves repo metadata (topics, last push) empty. |
| `RADAR_MODEL` | classify | Claude model id |
| `TECH_RADAR_ROOT` | both `nix run` apps | Repository root; defaults to the current directory |
| `QT_QPA_PLATFORM=offscreen` | gui | Headless; with `-- --snapshot=/abs/dir` it saves one PNG per screen and exits |

Set automatically by the Nix wrapper; needed only when running `qml qml/Main.qml` by hand:
`QML_XHR_ALLOW_FILE_READ=1`, `QML_IMPORT_PATH`, `QT_PLUGIN_PATH`, `QT_FORCE_STDERR_LOGGING=1`.

## Classification

| Field | Values |
|---|---|
| Quadrant | Techniques, Tools, Platforms, Languages & Frameworks |
| Ring | Adopt, Trial, Assess, Hold |
| Position in ring | Confidence; closer to the centre = more confident |
| Domain | Free-text field label (not a Thoughtworks category) |

Definitions are quoted from Thoughtworks in `backend/definitions.py`. Every placement is a model
judgment from public evidence, not production experience.
