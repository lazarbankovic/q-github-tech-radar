# tech-radar

Daily [github-discovery](https://github.com/alloevil/github-discovery) picks, placed on a
Thoughtworks-style Technology Radar and shown as a rotating QML dashboard.

```mermaid
flowchart LR
  D[github-discovery<br/>data/discovery-DATE.json] --> B[backend/classify.py]
  G[GitHub: repo API, README, releases.atom] --> B
  B -->|claude -p --json-schema| C[Claude Sonnet]
  C --> B
  B --> J[data/radar-latest.json<br/>data/images/]
  J --> Q[qml/Main.qml]
  Q --> S1[Radar] -->|20 s| S2[Ranking] -->|20 s| S3[Top Picks] -->|20 s| S1
```

| Part | What it does |
|---|---|
| Backend | Reads the newest discovery JSON, enriches each repo from GitHub, asks Claude for quadrant, ring, in-ring position, rationale and evidence; writes `data/radar-<date>.json` and `data/radar-latest.json`. |
| Frontend | Pure QML. Displays the latest JSON only, re-reads it every 60 s. |

## Run

```bash
nix run .#classify            # classify the newest discovery file (run from the repo root)
nix run .#gui                 # dashboard
nix develop                   # python3 + Qt env for hacking
```

Backend options: `--date YYYY-MM-DD`, `--limit 50`, `--jobs 4`, `--force` (ignore cache),
`--model <id>` (default `claude-sonnet-5-6`, or `RADAR_MODEL`).

Dashboard keys: `←`/`→` switch screen, `Space` pause, `F` fullscreen, `Q` quit.
Hovering a blip pauses the rotation; clicking a blip or a ranking row opens it in Top Picks.

Screenshots without a display:

```bash
QT_QPA_PLATFORM=offscreen nix run .#gui -- --snapshot=/abs/dir   # 4 PNGs, then exits
```

## Classification

Quadrants and rings are the Thoughtworks Radar definitions, quoted verbatim from
<https://www.thoughtworks.com/radar/faq> in `backend/definitions.py`. The outer ring is **Hold**,
defined by the Thoughtworks enterprise-radar guide; the current FAQ calls the same ring Caution.

| Field | Meaning |
|---|---|
| `quadrant` | Techniques, Tools, Platforms, Languages & Frameworks |
| `ring` | Adopt, Trial, Assess, Hold |
| `confidence` | Radial position inside the ring; 1 = next to the inner ring. The FAQ gives radial position this meaning; angular position carries none and is only spread for legibility. |
| `rationale`, `evidence` | Why the model placed it there; shown in the GUI. |

Thoughtworks places blips by board vote, and Trial requires first-hand production use. The model
has neither, so every placement is a **model judgment from public evidence** (metadata, release
history, README) and is labelled as such in the GUI.

## Runtime requirements

- `claude` CLI, logged in. Classification runs through `claude -p` (first-party), with
  `ANTHROPIC_*` variables removed from its environment.
- GitHub: unauthenticated API limit is 60 requests/hour; the backend makes one `/repos` call per
  repo and caches it for 20 h. Set `GITHUB_TOKEN` to raise the limit. README and releases come
  from `raw.githubusercontent.com` and `releases.atom`, which do not count against the API limit.

## Data

`data/` (git-ignored):

| Path | Content |
|---|---|
| `radar-latest.json`, `radar-<date>.json` | Dashboard input |
| `images/<owner>__<repo>.*` | First non-badge README image, else the GitHub OpenGraph card |
| `cache/github/` | Repo metadata, 20 h TTL |
| `cache/classify/` | Classifications keyed by `full_name@pushed_at`; a repo is re-classified only after a new push |
