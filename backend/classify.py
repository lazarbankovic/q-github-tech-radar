#!/usr/bin/env python3
"""Classify github-discovery picks onto a Thoughtworks-style Technology Radar.

Pipeline: discovery JSON -> GitHub metadata/README/releases -> Claude (via `claude -p`)
-> data/radar-<date>.json (+ radar-latest.json) and data/images/.

Stdlib only. The Claude Code CLI provides authentication; no API key is read here.
"""
from __future__ import annotations

import argparse
import concurrent.futures as cf
import glob
import json
import os
import re
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
from datetime import datetime, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import definitions as D  # noqa: E402

PROJECT_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_DISCOVERY_DIR = Path.home() / "code" / "github-discovery" / "data"
DEFAULT_OUT_DIR = PROJECT_ROOT / "data"
DEFAULT_MODEL = os.environ.get("RADAR_MODEL", "claude-sonnet-5-6")
UA = "tech-radar/1.0 (+github-discovery consumer)"
README_CHARS = 6000
GITHUB_META_TTL_S = 20 * 3600

SCHEMA = {
    "type": "object",
    "properties": {
        "summary": {"type": "string", "description": "One plain sentence: what this project is."},
        "domain": {
            "type": "string",
            "description": "Field the project belongs to, 1-3 words, Title Case, general and reusable "
                           "across projects (for example Networking, AI Agents, Security, Databases).",
        },
        "quadrant": {"type": "string", "enum": list(D.QUADRANTS)},
        "ring": {"type": "string", "enum": list(D.RINGS)},
        "confidence": {
            "type": "number", "minimum": 0, "maximum": 1,
            "description": "Radial position inside the ring: 1 = right next to the inner ring "
                           "(increasingly confident), 0 = at the outer edge.",
        },
        "rationale": {"type": "string", "description": "1-2 sentences justifying the ring and quadrant."},
        "evidence": {
            "type": "array", "items": {"type": "string"}, "maxItems": 4,
            "description": "Short concrete signals from the input that drove the decision.",
        },
    },
    "required": ["summary", "domain", "quadrant", "ring", "confidence", "rationale", "evidence"],
    "additionalProperties": False,
}


def system_prompt() -> str:
    q = "\n".join(f"- {k}: {v}" for k, v in D.QUADRANTS.items())
    r = "\n".join(f"- {k}: {v}" for k, v in D.RINGS.items())
    return f"""You act as a member of a Technology Advisory Board placing one GitHub repository on a
Technology Radar. Use the Thoughtworks definitions below verbatim; do not invent categories.

QUADRANTS ({D.SOURCE_URL}):
{q}

RINGS, from the centre outwards (Hold: {D.HOLD_SOURCE_URL}):
{r}

RULES OF THUMB: {D.RULES_OF_THUMB}

POSITION: {D.POSITION}

You have no production experience with the repository. Judge only from the evidence supplied
(metadata, release history, README). Where a ring definition requires first-hand production use,
use the closest observable proxy (stable versioned releases, documented adopters, maturity of the
project and its ecosystem) and name that proxy in the rationale. Popularity or star growth alone
is not proof of maturity. Prefer Assess for young or unproven projects. Use Hold when the
evidence shows concrete risk: signs of manufactured popularity, abandonment, licensing or
security concerns, or a pattern the industry should avoid. Be concise and factual.

DOMAIN is not part of the Thoughtworks radar: it is a short label for the field the project
serves (what it is about, not how mature it is). Prefer common, broad terms so that similar
projects share the same label."""


# ---------------------------------------------------------------- helpers

def log(msg: str) -> None:
    print(f"[{datetime.now():%H:%M:%S}] {msg}", file=sys.stderr, flush=True)


def safe_name(full_name: str) -> str:
    return re.sub(r"[^A-Za-z0-9._-]", "_", full_name.replace("/", "__"))


def http_get(url: str, headers: dict | None = None, timeout: int = 30) -> tuple[int, bytes, dict]:
    req = urllib.request.Request(url, headers={"User-Agent": UA, **(headers or {})})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return r.status, r.read(), dict(r.headers)
    except urllib.error.HTTPError as e:
        return e.code, e.read() or b"", dict(e.headers or {})
    except (urllib.error.URLError, TimeoutError, OSError) as e:
        log(f"  network error {url}: {e}")
        return 0, b"", {}


def write_json_atomic(path: Path, data) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=path.parent, prefix=".tmp-", suffix=".json")
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=1)
    os.replace(tmp, path)


def guard_out_dir(out: Path) -> Path:
    """Refuse to write anywhere dangerous (empty path, /, $HOME itself)."""
    if not str(out).strip():
        sys.exit("refusing: empty output directory")
    out = out.expanduser().resolve()
    if out == Path("/") or out == Path.home().resolve() or len(out.parts) < 3:
        sys.exit(f"refusing to write into {out}")
    return out


# ---------------------------------------------------------------- inputs

def load_discovery(discovery_dir: Path, date: str | None) -> tuple[dict, list[dict]]:
    if date:
        path = discovery_dir / f"discovery-{date}.json"
    else:
        files = sorted(glob.glob(str(discovery_dir / "discovery-????-??-??.json")))
        if not files:
            sys.exit(f"no discovery-*.json in {discovery_dir}")
        path = Path(files[-1])
    log(f"discovery input: {path}")
    d = json.loads(path.read_text(encoding="utf-8"))
    repos = []
    for kind in ("new", "repeat"):
        for r in d.get(kind, []):
            repos.append({**r, "discovery_kind": kind})
    repos.sort(key=lambda r: (-r.get("scores", {}).get("total", 0), r.get("rank", 999)))
    return d, repos


def github_meta(full_name: str, cache_dir: Path) -> dict:
    cache = cache_dir / "github" / f"{safe_name(full_name)}.json"
    if cache.exists() and time.time() - cache.stat().st_mtime < GITHUB_META_TTL_S:
        return json.loads(cache.read_text(encoding="utf-8"))
    headers = {"Accept": "application/vnd.github+json"}
    if os.environ.get("GITHUB_TOKEN"):
        headers["Authorization"] = f"Bearer {os.environ['GITHUB_TOKEN']}"
    status, body, hdrs = http_get(f"https://api.github.com/repos/{full_name}", headers)
    if status != 200:
        log(f"  GitHub API {status} for {full_name} (remaining={hdrs.get('X-RateLimit-Remaining', '?')})")
        if cache.exists():
            return json.loads(cache.read_text(encoding="utf-8"))
        return {}
    j = json.loads(body)
    meta = {k: j.get(k) for k in (
        "pushed_at", "created_at", "updated_at", "topics", "open_issues_count", "homepage",
        "default_branch", "archived", "subscribers_count", "size")}
    meta["owner_type"] = (j.get("owner") or {}).get("type")
    write_json_atomic(cache, meta)
    return meta


def fetch_readme(full_name: str) -> tuple[str, str]:
    """Return (readme_text, raw_base_url)."""
    base = f"https://raw.githubusercontent.com/{full_name}/HEAD/"
    for name in ("README.md", "readme.md", "Readme.md", "README.rst", "README.markdown", "README"):
        status, body, _ = http_get(base + name)
        if status == 200 and body:
            return body.decode("utf-8", errors="replace"), base
    return "", base


def fetch_releases(full_name: str) -> dict:
    status, body, _ = http_get(f"https://github.com/{full_name}/releases.atom")
    if status != 200 or not body:
        return {"count_recent": 0}
    try:
        root = ET.fromstring(body)
    except ET.ParseError:
        return {"count_recent": 0}
    ns = {"a": "http://www.w3.org/2005/Atom"}
    entries = root.findall("a:entry", ns)
    out = {"count_recent": len(entries)}  # the feed lists at most the 10 newest
    if entries:
        out["latest_title"] = (entries[0].findtext("a:title", default="", namespaces=ns) or "").strip()
        out["latest_date"] = entries[0].findtext("a:updated", default="", namespaces=ns)
        out["oldest_listed_date"] = entries[-1].findtext("a:updated", default="", namespaces=ns)
    return out


BADGE_RE = re.compile(
    r"shields\.io|badge|badgen|travis-ci|codecov|coveralls|circleci|/workflows/|actions/workflow|"
    r"github\.com/sponsors|buymeacoffee|ko-fi|discord|twitter\.com|x\.com/|gitter|"
    r"star-history|api\.star|trendshift|vercel\.com/button|deploy|contrib\.rocks|\.gif(\?|$)",
    re.I)
IMG_RE = re.compile(r"!\[[^\]]*\]\(\s*<?([^)\s>]+)>?[^)]*\)|<img[^>]+src=[\"']([^\"']+)[\"']", re.I)


def readme_images(readme: str, raw_base: str, full_name: str) -> list[str]:
    urls = []
    for m in IMG_RE.finditer(readme):
        u = (m.group(1) or m.group(2) or "").strip()
        if not u or BADGE_RE.search(u):
            continue
        if u.startswith("//"):
            u = "https:" + u
        elif not re.match(r"https?://", u):
            u = urllib.parse.urljoin(raw_base, u.lstrip("./"))
        # github.com/.../blob/... -> raw
        bm = re.match(r"https://github\.com/([^/]+/[^/]+)/blob/(.+)", u)
        if bm:
            u = f"https://raw.githubusercontent.com/{bm.group(1)}/{bm.group(2)}"
        if u not in urls:
            urls.append(u)
    return urls[:5]


EXT = {"image/png": ".png", "image/jpeg": ".jpg", "image/webp": ".webp", "image/svg+xml": ".svg"}


def fetch_image(full_name: str, candidates: list[str], img_dir: Path) -> dict:
    img_dir.mkdir(parents=True, exist_ok=True)
    stem = safe_name(full_name)
    for existing in img_dir.glob(stem + ".*"):
        if existing.suffix not in EXT.values():
            continue   # skip the .source sidecar
        meta = img_dir / (stem + ".source")
        return {"file": f"images/{existing.name}",
                "source": meta.read_text().strip() if meta.exists() else "cached"}
    og = f"https://opengraph.githubassets.com/1/{full_name}"
    for kind, url in [("readme", u) for u in candidates] + [("opengraph", og)]:
        status, body, hdrs = http_get(url, timeout=20)
        ctype = (hdrs.get("Content-Type") or hdrs.get("content-type") or "").split(";")[0].strip()
        if status != 200 or ctype not in EXT or len(body) < 3000:
            continue
        name = stem + EXT[ctype]
        (img_dir / name).write_bytes(body)
        (img_dir / (stem + ".source")).write_text(f"{kind} {url}\n")
        return {"file": f"images/{name}", "source": f"{kind} {url}"}
    return {}


# ---------------------------------------------------------------- classification

def build_user_prompt(repo: dict, meta: dict, releases: dict, readme: str) -> str:
    facts = {
        "repository": repo["full_name"],
        "description": repo.get("description"),
        "language": repo.get("language"),
        "license": repo.get("license"),
        "stars": repo.get("stars"),
        "forks": repo.get("forks"),
        "age_days": repo.get("age_days"),
        "stars_per_day_measured": repo.get("real_daily_stars"),
        "stars_per_day_lifetime_avg": repo.get("daily_stars"),
        "has_ci": repo.get("has_ci"),
        "discovered_via": repo.get("sources"),
        "discovery_scores": repo.get("scores"),
        "topics": meta.get("topics"),
        "owner_type": meta.get("owner_type"),
        "archived": meta.get("archived"),
        "open_issues": meta.get("open_issues_count"),
        "last_push": meta.get("pushed_at"),
        "created": meta.get("created_at"),
        "releases": releases,
    }
    text = readme[:README_CHARS]
    if len(readme) > README_CHARS:
        text += "\n[... README truncated ...]"
    return ("Place this repository on the radar.\n\nFACTS (JSON):\n"
            + json.dumps(facts, ensure_ascii=False, indent=1)
            + "\n\nREADME:\n" + (text or "(no README found)"))


def claude_classify(prompt: str, model: str, workdir: Path) -> tuple[dict, str]:
    env = {k: v for k, v in os.environ.items()
           if k not in ("ANTHROPIC_API_KEY", "ANTHROPIC_AUTH_TOKEN", "ANTHROPIC_BASE_URL")}
    cmd = ["claude", "-p", "--model", model, "--tools", "", "--output-format", "json",
           "--system-prompt", system_prompt(), "--json-schema", json.dumps(SCHEMA)]
    last_err = ""
    for attempt in range(3):
        p = subprocess.run(cmd, input=prompt, capture_output=True, text=True,
                           cwd=workdir, env=env, timeout=300)
        for line in reversed(p.stdout.splitlines()):
            line = line.strip()
            if not line.startswith("{"):
                continue
            try:
                d = json.loads(line)
            except json.JSONDecodeError:
                continue
            out = d.get("structured_output")
            if not d.get("is_error") and isinstance(out, dict):
                used = next(iter(d.get("modelUsage") or {}), model)
                return out, used
            last_err = str(d.get("result"))[:300]
            break
        else:
            last_err = (p.stderr or p.stdout)[-300:]
        log(f"  claude attempt {attempt + 1} failed: {last_err}")
        time.sleep(5 * (attempt + 1))
    raise RuntimeError(last_err)


def process(repo: dict, args, out_dir: Path, workdir: Path) -> dict:
    name = repo["full_name"]
    cache_dir = out_dir / "cache"
    meta = github_meta(name, cache_dir)
    pushed = meta.get("pushed_at") or f"discovery:{args.discovery_date}"
    key = f"{name}@{pushed}"
    ccache = cache_dir / "classify" / f"{safe_name(name)}.json"

    readme, raw_base = "", f"https://raw.githubusercontent.com/{name}/HEAD/"
    cls = None
    if ccache.exists() and not args.force:
        c = json.loads(ccache.read_text(encoding="utf-8"))
        if c.get("key") == key and "domain" in c:   # older cache entries predate `domain`
            cls = c
    releases = cls.get("releases") if cls else None
    has_image = any(f.suffix in EXT.values() for f in (out_dir / "images").glob(safe_name(name) + ".*"))
    need_readme = cls is None or not has_image
    if need_readme:
        readme, raw_base = fetch_readme(name)
    if cls is None:
        releases = fetch_releases(name)
        prompt = build_user_prompt(repo, meta, releases, readme)
        result, used_model = claude_classify(prompt, args.model, workdir)
        cls = {"key": key, "model": used_model, "classified_at": datetime.now(timezone.utc).isoformat(),
               "releases": releases, **result}
        write_json_atomic(ccache, cls)
        log(f"  {name}: {cls['ring']} / {cls['quadrant']} / {cls['domain']} ({used_model})")
    else:
        log(f"  {name}: cached {cls['ring']} / {cls['quadrant']}")

    image = fetch_image(name, readme_images(readme, raw_base, name), out_dir / "images")
    growth_measured = repo.get("real_daily_stars") is not None
    return {
        "full_name": name,
        "url": repo.get("url") or f"https://github.com/{name}",
        "description": repo.get("description") or "",
        "language": repo.get("language"),
        "license": repo.get("license"),
        "stars": repo.get("stars"),
        "forks": repo.get("forks"),
        "age_days": repo.get("age_days"),
        "growth_per_day": repo.get("real_daily_stars") if growth_measured else repo.get("daily_stars"),
        "growth_measured": growth_measured,
        "sources": repo.get("sources") or [repo.get("source")],
        "discovery_kind": repo.get("discovery_kind"),
        "scores": repo.get("scores", {}),
        "topics": meta.get("topics") or [],
        "pushed_at": meta.get("pushed_at"),
        "releases": releases or {},
        "image": image,
        "classification": {k: cls[k] for k in
                           ("summary", "domain", "quadrant", "ring", "confidence", "rationale", "evidence", "model",
                            "classified_at")},
    }


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--discovery-dir", type=Path, default=DEFAULT_DISCOVERY_DIR)
    ap.add_argument("--date", help="discovery date YYYY-MM-DD (default: newest file)")
    ap.add_argument("--out", type=Path, default=DEFAULT_OUT_DIR)
    ap.add_argument("--limit", type=int, default=50)
    ap.add_argument("--model", default=DEFAULT_MODEL)
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--force", action="store_true", help="ignore the classification cache")
    args = ap.parse_args()

    out_dir = guard_out_dir(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)
    disc, repos = load_discovery(args.discovery_dir.expanduser(), args.date)
    args.discovery_date = disc.get("date")
    repos = repos[: args.limit]
    log(f"{len(repos)} repos, model {args.model}")

    workdir = Path(tempfile.mkdtemp(prefix="tech-radar-claude-"))  # empty cwd: no CLAUDE.md context
    results, failures = [], []
    with cf.ThreadPoolExecutor(max_workers=max(1, args.jobs)) as pool:
        futs = {pool.submit(process, r, args, out_dir, workdir): r for r in repos}
        for f in cf.as_completed(futs):
            r = futs[f]
            try:
                results.append(f.result())
            except Exception as e:  # keep going; report at the end
                failures.append({"full_name": r["full_name"], "error": str(e)[:300]})
                log(f"  FAILED {r['full_name']}: {e}")

    order = {r["full_name"]: i for i, r in enumerate(repos)}
    results.sort(key=lambda x: order[x["full_name"]])
    for i, r in enumerate(results, 1):
        r["rank"] = i

    doc = {
        "date": disc.get("date"),
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "discovery_generated_at": disc.get("generated_at"),
        "pool_size": disc.get("pool_size"),
        "definitions_source": D.SOURCE_URL,
        "quadrants": list(D.QUADRANTS),
        "rings": list(D.RINGS),
        "ring_definitions": D.RINGS,
        "quadrant_definitions": D.QUADRANTS,
        "judgment_note": "Ring, quadrant and domain are model judgments from public evidence, not first-hand production experience.",
        "repos": results,
        "failures": failures,
    }
    write_json_atomic(out_dir / f"radar-{doc['date']}.json", doc)
    write_json_atomic(out_dir / "radar-latest.json", doc)
    log(f"wrote {len(results)} repos ({len(failures)} failed) -> {out_dir / 'radar-latest.json'}")
    if failures and not results:
        sys.exit(1)


if __name__ == "__main__":
    main()
