#!/usr/bin/env python3
"""Meshy API client for DEAD AIR.

All Meshy generation goes through this tool so that:
  * every task is written to the credit ledger (assets_src/meshy/ledger.jsonl),
  * a task is never created twice after a timeout (resume it with `wait`/`resume`),
  * results are downloaded before Meshy deletes them (3-day retention),
  * a credit reserve is kept so a batch can't drain the monthly balance.

Run `python3 tools/meshy/meshy.py --help` for usage. Stdlib only.
"""

import argparse
import base64
import fcntl
import json
import mimetypes
import os
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

API = "https://api.meshy.ai"
ROOT = Path(__file__).resolve().parents[2]
OUT_ROOT = ROOT / "assets_src" / "meshy"
LEDGER = OUT_ROOT / "ledger.jsonl"
LIBRARY_CACHE = Path(__file__).resolve().parent / "animation_library.json"
DEFAULT_RESERVE = int(os.environ.get("MESHY_RESERVE", "50"))
MAX_WAIT_SECONDS = 60 * 60

ENDPOINTS = {
    "text-to-3d": "/openapi/v2/text-to-3d",
    "image-to-3d": "/openapi/v1/image-to-3d",
    "multi-image-to-3d": "/openapi/v1/multi-image-to-3d",
    "remesh": "/openapi/v1/remesh",
    "convert": "/openapi/v1/convert",
    "resize": "/openapi/v1/resize",
    "uv-unwrap": "/openapi/v1/uv-unwrap",
    "retexture": "/openapi/v1/retexture",
    "rigging": "/openapi/v1/rigging",
    "animations": "/openapi/v1/animations",
    "text-to-motion": "/openapi/v1/text-to-motion",
    "text-to-image": "/openapi/v1/text-to-image",
    "image-to-image": "/openapi/v1/image-to-image",
    "auto-split": "/openapi/v1/print/split",
}

# Parameters that accept a URL or data URI; a local file path given here is inlined as a data URI.
URL_PARAMS = {
    "image_url", "texture_image_url", "image_style_url", "model_url",
    "image_urls", "multiview_image_urls", "reference_image_urls",
}

IMAGE_MODEL_COST = {
    "nano-banana": 3, "nano-banana-2": 6, "nano-banana-2-lite": 3, "nano-banana-pro": 9,
}

FINAL = {"SUCCEEDED", "FAILED", "CANCELED"}

# Per-class generation settings (Allan, 15/10/2026: "generate according to what we need"). The budget
# table and the reasons are in docs/ASSET_LIST.md ("Orçamento de polígonos e presets do Meshy").
# A preset only fills what -p/--json did not set. Polycount and topology need should_remesh (they
# are ignored without it); geometry_resolution is Ultra (+5 credits, preview/image-to-3d only, and
# 4k is not available on multi-image-to-3d).
PRESETS = {
    # Hellem, the operator, the survivors: rigged and animated, seen close in first person. Quads
    # bend cleanly at elbows, knees and shoulders; 50k keeps faces and hands round.
    # In an A pose (the rig fits arms clear of the body: the Meshy skill's advice for rigging).
    "character": {"ai_model": "latest", "geometry_resolution": "4k", "should_remesh": True,
                  "topology": "quad", "target_polycount": 50000, "pose_mode": "a-pose",
                  "enable_pbr": True, "budget": 60000},
    # What the camera or a hand meets up close (consoles, the valve, the arm, held tools): adaptive
    # high puts the faces on the detail (bolts, edges, lettering) and few on flat panels.
    "hero": {"ai_model": "latest", "geometry_resolution": "4k", "should_remesh": True, "enable_pbr": True,
             "topology": "triangle", "decimation_mode": 2, "budget": 120000},
    # Ordinary props seen from a metre or more (boxes, mugs, chairs, crates).
    "prop": {"ai_model": "latest", "geometry_resolution": "2k", "should_remesh": True, "enable_pbr": True,
             "topology": "triangle", "target_polycount": 25000, "budget": 35000},
    # Background dressing, distant city things, CCTV-only sets (640x480 feeds).
    "background": {"ai_model": "latest", "should_remesh": True,
                   "topology": "triangle", "target_polycount": 8000, "budget": 12000},
}
GEOMETRY_ENDPOINTS = {"text-to-3d", "image-to-3d", "multi-image-to-3d"}


# ---------------------------------------------------------------- helpers

def die(msg, code=1):
    print(f"error: {msg}", file=sys.stderr)
    sys.exit(code)


def log(msg):
    print(msg, file=sys.stderr, flush=True)


# Two Meshy accounts (Allan, 12/10/2026): MESHY_API_KEY first; when its balance cannot cover a task
# (keeping the reserve), MESHY_API_KEY_2. A task lives on the account that created it, so the ledger
# records the account number (never the key) and every later call for that task uses it. One key per
# account: two keys of the same account would count its credits twice (13/10: account 1's new key
# replaced its old one).
KEY_NAMES = ["MESHY_API_KEY", "MESHY_API_KEY_2"]
ACCOUNT = 1   # 1-based, the account the next request goes to


def _read_key(name):
    key = os.environ.get(name)
    if not key:
        env_file = ROOT / ".env"
        if env_file.exists():
            for line in env_file.read_text().splitlines():
                if line.startswith(name + "="):
                    key = line.split("=", 1)[1].strip().strip('"').strip("'")
    return key or None


def accounts():
    """Account numbers (1-based) that have a key configured."""
    return [i + 1 for i, n in enumerate(KEY_NAMES) if _read_key(n)]


def use_account(n):
    global ACCOUNT
    ACCOUNT = n


def api_key():
    key = _read_key(KEY_NAMES[ACCOUNT - 1])
    if not key:
        die(f"{KEY_NAMES[ACCOUNT - 1]} not set (env var or .env at the repo root)")
    return key


def account_of(task_id):
    """The account a task was created on (ledger), 1 when unknown (tasks before 12/10 accounts)."""
    for e in ledger_read():
        if e.get("task_id") == task_id and e.get("account"):
            return int(e["account"])
    return 1


def request(method, path, body=None, timeout=30):
    """Returns (status, headers, parsed_json_or_text). Never raises on HTTP errors."""
    url = path if path.startswith("http") else API + path
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("Authorization", f"Bearer {api_key()}")
    if data is not None:
        req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            raw = resp.read().decode()
            status, headers = resp.status, resp.headers
    except urllib.error.HTTPError as e:
        raw = e.read().decode(errors="replace")
        status, headers = e.code, e.headers
    try:
        payload = json.loads(raw) if raw else None
    except json.JSONDecodeError:
        payload = raw
    return status, headers, payload


def retry_after(headers, default=5):
    try:
        return max(1, int(headers.get("Retry-After", default)))
    except (TypeError, ValueError):
        return default


def now_iso():
    return datetime.now(timezone.utc).isoformat(timespec="seconds")


def ledger_append(entry):
    OUT_ROOT.mkdir(parents=True, exist_ok=True)
    entry = {"ts": now_iso(), **entry}
    with LEDGER.open("a") as f:
        f.write(json.dumps(entry, ensure_ascii=False) + "\n")


def ledger_read():
    if not LEDGER.exists():
        return []
    return [json.loads(line) for line in LEDGER.read_text().splitlines() if line.strip()]


def summarize_params(params):
    def short(v):
        if isinstance(v, str) and len(v) > 200:
            return v[:60] + f"...<{len(v)} chars>"
        if isinstance(v, list):
            return [short(x) for x in v]
        return v
    return {k: short(v) for k, v in params.items()}


def parse_value(raw):
    try:
        return json.loads(raw)
    except json.JSONDecodeError:
        return raw


def to_data_uri(path):
    mime = mimetypes.guess_type(str(path))[0] or "application/octet-stream"
    if path.suffix.lower() == ".glb":
        mime = "model/gltf-binary"
    return f"data:{mime};base64," + base64.b64encode(path.read_bytes()).decode()


def inline_local_files(params):
    for key in URL_PARAMS & params.keys():
        value = params[key]
        values = value if isinstance(value, list) else [value]
        converted = []
        for v in values:
            p = Path(v) if isinstance(v, str) and not v.startswith(("http", "data:")) else None
            if p and not p.is_absolute():
                p = ROOT / p
            converted.append(to_data_uri(p) if p and p.exists() else v)
        params[key] = converted if isinstance(value, list) else converted[0]
    return params


def slugify(text):
    return re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")[:60] or "asset"


# ---------------------------------------------------------------- cost estimate

def estimate(endpoint, p):
    """Credit estimate from https://docs.meshy.ai/api/pricing (October 2026)."""
    ultra = 5 if (p.get("geometry_resolution") in ("2k", "4k") or p.get("ultra_mode")) else 0
    t2 = p.get("model_type") == "smart-topology"
    lite = p.get("ai_model") == "meshy-6-lite"
    if endpoint == "text-to-3d":
        if p.get("mode") == "refine":
            return 15 if p.get("texture_resolution") == "8k" else 10
        return (5 if (t2 or lite) else 20) + ultra
    if endpoint in ("image-to-3d", "multi-image-to-3d"):
        res = p.get("texture_resolution", "2k")
        if not p.get("should_texture", True):
            return (5 if (t2 or lite) else 20) + ultra
        if t2:
            return (20 if res == "8k" else 15) + ultra
        if lite:
            return 15 + ultra
        return (35 if res == "8k" else 30) + ultra
    if endpoint == "retexture":
        return 15 if p.get("texture_resolution") == "8k" else 10
    if endpoint in ("text-to-image", "image-to-image"):
        model = p.get("ai_model", "")
        if model.startswith("gpt-image"):
            return 9 if endpoint == "text-to-image" else 12
        return IMAGE_MODEL_COST.get(model, 9)
    if endpoint == "animations":
        return 3 * len(p.get("action_ids") or [1])
    if endpoint == "text-to-motion":
        return 3 if p.get("mode") == "swift" else 10
    return {"remesh": 5, "uv-unwrap": 5, "rigging": 5, "convert": 1, "resize": 1, "auto-split": 10}[endpoint]


def balance():
    status, _, payload = request("GET", "/openapi/v1/balance")
    if status != 200:
        die(f"balance request failed ({status}): {payload}")
    return payload


# ---------------------------------------------------------------- task flow

def create_task(endpoint, params, slug, reserve, force):
    # One creation at a time across processes: three tasks started in parallel each read the same
    # balance and together went below the reserve (2026-10-12). The lock makes the balance check and
    # the create one step.
    lock = open(Path(__file__).resolve().parents[2] / "assets_src" / "meshy" / ".create.lock", "w")
    fcntl.flock(lock, fcntl.LOCK_EX)
    try:
        return _create_task(endpoint, params, slug, reserve, force)
    finally:
        fcntl.flock(lock, fcntl.LOCK_UN)
        lock.close()


def _create_task(endpoint, params, slug, reserve, force):
    est = estimate(endpoint, params)
    # A task built on another one (input_task_id, rig_task_id...) must stay on that task's account.
    linked = [v for k, v in params.items() if k.endswith("task_id") and isinstance(v, str)]
    pinned = account_of(linked[0]) if linked else None
    candidates = [pinned] if pinned else accounts()
    bal = None
    for n in candidates:
        use_account(n)
        bal = balance()["balance"]
        if bal - est >= reserve or force:
            break
        log(f"account {n} ({KEY_NAMES[n - 1]}): balance {bal} cannot cover {est} + reserve {reserve}")
    else:
        where = f"account {pinned}, which holds the input task" if pinned else "any account"
        die(f"estimated {est} credits would leave {bal - est} on {where}, below the reserve of {reserve}. "
            f"Use --force only if Allan approved spending the reserve.")
    log(f"creating {endpoint} task on account {ACCOUNT} (estimated {est} credits, balance {bal})")
    for attempt in range(6):
        try:
            status, headers, payload = request("POST", ENDPOINTS[endpoint], params, timeout=60)
        except (urllib.error.URLError, TimeoutError) as e:
            die(f"create request failed without a response ({e}). The task MAY exist. "
                f"Wait ~1 min, run `meshy.py list {endpoint}` and only recreate if it isn't there.", 4)
        if status == 429:
            wait = retry_after(headers)
            log(f"rate limited, retrying in {wait}s")
            time.sleep(wait)
            continue
        break
    if status >= 500:
        die(f"server error {status}: {payload}. The task MAY exist. Wait ~1 min, run "
            f"`meshy.py list {endpoint}` and only recreate if it isn't there.", 4)
    if status not in (200, 202):
        die(f"create failed ({status}): {payload}")
    task_id = payload["result"]
    ledger_append({"event": "created", "endpoint": endpoint, "task_id": task_id, "slug": slug,
                   "account": ACCOUNT, "est_credits": est, "balance_before": bal,
                   "params": summarize_params(params)})
    log(f"task {task_id} created")
    return task_id


def wait_task(endpoint, task_id, max_wait=MAX_WAIT_SECONDS):
    use_account(account_of(task_id))
    url = f"{ENDPOINTS[endpoint]}/{task_id}"
    deadline = None
    last = None
    while True:
        try:
            status, headers, task = request("GET", url)
        except (urllib.error.URLError, TimeoutError):
            time.sleep(5)
            continue
        if status == 429 or status >= 500:
            time.sleep(retry_after(headers))
            continue
        if status != 200:
            die(f"status request failed ({status}): {task}")
        if deadline is None:
            created = task.get("created_at", time.time() * 1000) / 1000
            deadline = created + max_wait
        state = (task.get("status"), task.get("progress"))
        if state != last:
            log(f"  {task_id}: {state[0]} {state[1] if state[1] is not None else ''}%")
            last = state
        if task.get("status") in FINAL:
            return task
        if time.time() > deadline:
            log(f"task {task_id} is still {task.get('status')} after {max_wait // 60} min. "
                f"It keeps running and is already paid for. Resume later with: "
                f"meshy.py wait {endpoint} {task_id}")
            sys.exit(3)
        time.sleep(retry_after(headers))


def collect_urls(node, prefix=""):
    """Every downloadable URL in a task object, keyed by a filename-friendly path."""
    found = []
    if isinstance(node, dict):
        for k, v in node.items():
            name = re.sub(r"_urls?$", "", k)
            found += collect_urls(v, f"{prefix}_{name}" if prefix else name)
    elif isinstance(node, list):
        for i, v in enumerate(node):
            found += collect_urls(v, f"{prefix}_{i}")
    elif isinstance(node, str) and node.startswith("http"):
        path = urllib.parse.urlparse(node).path
        ext = Path(path).suffix.lower()
        if ext and len(ext) <= 6:
            # model_urls.glb -> model.glb rather than model_glb.glb
            name = prefix.removesuffix("_" + ext[1:])
            found.append((name + ext, node))
    return found


def download_task(endpoint, task, slug):
    dest = OUT_ROOT / slug / f"{endpoint}_{task['id'][:8]}"
    dest.mkdir(parents=True, exist_ok=True)
    (dest / "task.json").write_text(json.dumps(task, indent=2, ensure_ascii=False))
    for filename, url in collect_urls(task):
        target = dest / filename
        if target.exists() and target.stat().st_size > 0:
            continue
        for attempt in range(3):
            try:
                with urllib.request.urlopen(url, timeout=120) as resp, target.open("wb") as f:
                    while chunk := resp.read(1 << 20):
                        f.write(chunk)
                break
            except (urllib.error.URLError, TimeoutError) as e:
                log(f"  download failed for {filename} ({e}), retry {attempt + 1}/3")
                time.sleep(3)
        else:
            log(f"  could not download {filename}")
    return dest


def finish(endpoint, task, slug, preset=None):
    status = task.get("status")
    use_account(account_of(task["id"]))
    entry = {"event": "final", "endpoint": endpoint, "task_id": task["id"], "slug": slug,
             "account": ACCOUNT, "status": status, "consumed_credits": task.get("consumed_credits")}
    try:
        # Recorded so the ledger can be reconciled with the real balance (an unexplained gap of
        # 36 credits appeared on 12/10/2026 with no matching task).
        entry["balance_after"] = balance()["balance"]
    except SystemExit:
        pass
    if status == "SUCCEEDED":
        dest = download_task(endpoint, task, slug)
        entry["dir"] = str(dest.relative_to(ROOT))
        report = {"task_id": task["id"], "status": status, "dir": entry["dir"],
                  "files": sorted(p.name for p in dest.iterdir())}
        glb = dest / "model.glb"
        if glb.exists():
            tris = glb_triangles(glb)
            entry["triangles"] = report["triangles"] = tris
            if preset and tris and tris > PRESETS[preset]["budget"]:
                report["warning"] = (f"{tris} triangles is over the {preset} budget of "
                                     f"{PRESETS[preset]['budget']}: remesh it (5 credits) before promoting")
                log(report["warning"])
        ledger_append(entry)
        print(json.dumps(report, indent=2))
        return
    entry["error"] = task.get("task_error")
    ledger_append(entry)
    die(f"task {task['id']} {status}: {task.get('task_error')} (FAILED tasks are refunded)", 2)


def slug_for(task_id):
    for e in reversed(ledger_read()):
        if e.get("task_id") == task_id and e.get("slug"):
            return e["slug"]
    return task_id[:8]


# ---------------------------------------------------------------- commands

DOCS_URL = "https://docs.meshy.ai/llms-full.txt"
DOCS_COPY = Path(__file__).resolve().parent / "meshy-docs.txt"


def _changelog_lines(text):
    """The dated entries of the API and web-app changelogs: {(section, date): [bullet, ...]}."""
    out = {}
    section, date, in_log = "", "", False
    for line in text.splitlines():
        if line.startswith("# "):
            in_log = "changelog" in line.lower() or "release notes" in line.lower()
            section, date = line[2:].strip(), ""
            continue
        if not in_log:
            continue
        if line.startswith("## "):
            date = line[3:].strip()
        elif line.startswith("### "):
            date = (date.split(" · ")[0] + " · " + line[4:].strip().strip("`")) if date else line[4:].strip()
        elif line.startswith("- ") and date:
            out.setdefault((section, date), []).append(line[2:].strip())
    return out


def cmd_news(args):
    """What Meshy released since the offline copy of the docs (tools/meshy/meshy-docs.txt)."""
    try:
        with urllib.request.urlopen(DOCS_URL, timeout=60) as resp:
            fresh = resp.read().decode("utf-8", "replace")
    except (urllib.error.URLError, TimeoutError) as e:
        die(f"could not fetch {DOCS_URL}: {e}")
    old = DOCS_COPY.read_text() if DOCS_COPY.exists() else ""
    before = {b for bullets in _changelog_lines(old).values() for b in bullets}
    new = [(key, b) for key, bullets in _changelog_lines(fresh).items() for b in bullets if b not in before]
    if not new and fresh == old:
        print("No changes since the offline copy.")
        return
    if new:
        print(f"{len(new)} new changelog entries:")
        last = None
        for (section, date), bullet in new:
            if (section, date) != last:
                print(f"\n[{section}] {date}")
                last = (section, date)
            print(f"  - {bullet[:600]}")
    else:
        print("The docs changed (no new changelog entries): grep the copy after --update.")
    if args.update:
        DOCS_COPY.write_text(fresh)
        print(f"\nUpdated {DOCS_COPY.relative_to(ROOT)} ({len(fresh)} bytes).")
    else:
        print("\nRun with --update to refresh the offline copy.")


def cmd_balance(args):
    out = {}
    total = 0
    for n in accounts():
        use_account(n)
        b = balance()
        resets = datetime.fromtimestamp(b["monthly_resets_at"] / 1000).strftime("%Y-%m-%d")
        out[f"account {n} ({KEY_NAMES[n - 1]})"] = {**b, "monthly_resets_on": resets}
        total += b["balance"]
    out["total"] = total
    print(json.dumps(out, indent=2))


def apply_preset(endpoint, params, name):
    """Fills in the preset's settings that `params` does not set already (the budget is kept aside)."""
    if not name:
        return params
    preset = dict(PRESETS[name])
    preset.pop("budget")
    if endpoint == "remesh":
        preset = {k: v for k, v in preset.items() if k in ("topology", "target_polycount", "decimation_mode")}
    if endpoint == "text-to-3d":
        preset.pop("enable_pbr", None)   # a preview has no texture: PBR is asked on the refine
    elif endpoint not in GEOMETRY_ENDPOINTS or params.get("mode") == "refine":
        die(f"--preset applies to text-to-3d (preview), image-to-3d, multi-image-to-3d and remesh, not {endpoint}")
    if endpoint == "multi-image-to-3d" and preset.get("geometry_resolution") == "4k":
        preset["geometry_resolution"] = "2k"
    if "decimation_mode" in params or "target_polycount" in params:   # the caller chose the count
        preset.pop("decimation_mode", None)
        preset.pop("target_polycount", None)
    for k, v in preset.items():
        params.setdefault(k, v)
    return params


def glb_triangles(path):
    """Triangle count of a .glb (all meshes, as drawn)."""
    import struct
    data = Path(path).read_bytes()
    if data[:4] != b"glTF":
        return None
    length = struct.unpack("<I", data[12:16])[0]
    gltf = json.loads(data[20:20 + length])
    tris = 0
    for mesh in gltf.get("meshes", []):
        for prim in mesh["primitives"]:
            acc = prim.get("indices", prim["attributes"]["POSITION"])
            tris += gltf["accessors"][acc]["count"] // 3
    return tris


def build_params(args):
    params = {}
    if args.json:
        src = Path(args.json)
        params.update(json.loads(src.read_text() if src.exists() else args.json))
    for item in args.param or []:
        if "=" not in item:
            die(f"bad -p value {item!r}, expected key=value")
        k, v = item.split("=", 1)
        params[k] = parse_value(v)
    params = apply_preset(args.endpoint, params, getattr(args, "preset", None))
    return inline_local_files(params)


def cmd_estimate(args):
    print(estimate(args.endpoint, build_params(args)))


def cmd_create(args):
    params = build_params(args)
    slug = slugify(args.slug or params.get("prompt") or args.endpoint)
    task_id = create_task(args.endpoint, params, slug, args.reserve, args.force)
    if args.no_wait:
        print(json.dumps({"task_id": task_id, "endpoint": args.endpoint, "slug": slug}))
        return
    finish(args.endpoint, wait_task(args.endpoint, task_id), slug, args.preset)


def cmd_wait(args):
    slug = slugify(args.slug) if args.slug else slug_for(args.task_id)
    finish(args.endpoint, wait_task(args.endpoint, args.task_id), slug)


def cmd_get(args):
    use_account(account_of(args.task_id))
    status, _, payload = request("GET", f"{ENDPOINTS[args.endpoint]}/{args.task_id}")
    print(json.dumps(payload, indent=2, ensure_ascii=False))
    if status != 200:
        sys.exit(1)


def cmd_list(args):
    q = urllib.parse.urlencode({"page_size": args.limit, "sort_by": "-created_at"})
    status, _, payload = request("GET", f"{ENDPOINTS[args.endpoint]}?{q}")
    if status != 200:
        die(f"list failed ({status}): {payload}")
    for t in payload:
        created = datetime.fromtimestamp(t["created_at"] / 1000).strftime("%Y-%m-%d %H:%M")
        label = (t.get("prompt") or t.get("text_style_prompt") or "")[:60]
        print(f"{t['id']}  {t['status']:<11} {created}  {label}")


def pending_tasks():
    tasks = {}
    for e in ledger_read():
        if e["event"] == "created":
            tasks[e["task_id"]] = e
        elif e["event"] == "final":
            tasks.pop(e["task_id"], None)
    return list(tasks.values())


def cmd_pending(args):
    for e in pending_tasks():
        print(f"{e['endpoint']:<16} {e['task_id']}  {e['slug']}  (created {e['ts']})")


def cmd_resume(args):
    for e in pending_tasks():
        log(f"resuming {e['endpoint']} {e['task_id']} ({e['slug']})")
        task = wait_task(e["endpoint"], e["task_id"])
        try:
            finish(e["endpoint"], task, e["slug"])
        except SystemExit as exc:
            if exc.code != 2:
                raise


def cmd_ledger(args):
    entries = ledger_read()
    finals = [e for e in entries if e["event"] == "final"]
    spent = sum(e.get("consumed_credits") or 0 for e in finals if e["status"] == "SUCCEEDED")
    by_slug = {}
    for e in finals:
        if e["status"] == "SUCCEEDED":
            by_slug[e["slug"]] = by_slug.get(e["slug"], 0) + (e.get("consumed_credits") or 0)
    for n in accounts():
        try:
            use_account(n)
            current = balance()
            print(f"account {n} balance now: {current['balance']} (monthly {current.get('monthly_credits')}, "
                  f"permanent {current.get('permanent_credits')})")
        except SystemExit:
            pass
    print(f"succeeded tasks: {sum(e['status'] == 'SUCCEEDED' for e in finals)}  "
          f"failed: {sum(e['status'] != 'SUCCEEDED' for e in finals)}  "
          f"pending: {len(pending_tasks())}  credits spent: {spent}")
    for slug, credits in sorted(by_slug.items(), key=lambda x: -x[1]):
        print(f"  {credits:>5}  {slug}")


def cmd_library(args):
    if args.refresh or not LIBRARY_CACHE.exists():
        status, _, payload = request("GET", "/openapi/v1/animations/library")
        if status != 200:
            die(f"library request failed ({status}): {payload}")
        LIBRARY_CACHE.write_text(json.dumps(payload, indent=1))
    items = json.loads(LIBRARY_CACHE.read_text())
    terms = [t.lower() for t in (args.search or [])]
    for it in items:
        hay = " ".join(str(it.get(k, "")) for k in ("name", "key", "category", "sub_category")).lower()
        if args.category and it.get("category", "").lower() != args.category.lower():
            continue
        if all(t in hay for t in terms):
            print(f"{it['action_id']:>5}  {it['name']:<40} {it['category']}/{it['sub_category']}")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="cmd", required=True)
    endpoints = sorted(ENDPOINTS)

    sub.add_parser("balance", help="show remaining credits").set_defaults(fn=cmd_balance)

    for name, fn, helptext in (("create", cmd_create, "create a task, wait, download results"),
                               ("estimate", cmd_estimate, "print the estimated credit cost")):
        p = sub.add_parser(name, help=helptext)
        p.add_argument("endpoint", choices=endpoints)
        p.add_argument("-p", "--param", action="append", metavar="KEY=VALUE",
                       help="request parameter; VALUE is parsed as JSON when possible. Local file "
                            "paths in *_url(s) params are sent as data URIs")
        p.add_argument("--json", help="request body as a JSON string or a path to a JSON file")
        if name == "create":
            p.add_argument("--slug", help="asset name used for the output folder")
            p.add_argument("--no-wait", action="store_true", help="return right after creating")
            p.add_argument("--reserve", type=int, default=DEFAULT_RESERVE,
                           help=f"credits that must remain after this task (default {DEFAULT_RESERVE})")
            p.add_argument("--force", action="store_true", help="ignore the credit reserve")
        p.add_argument("--preset", choices=sorted(PRESETS),
                       help="per-class polycount/topology/Ultra settings (docs/ASSET_LIST.md); "
                            "-p values win over it")
        p.set_defaults(fn=fn)

    p = sub.add_parser("wait", help="wait for an existing task and download it")
    p.add_argument("endpoint", choices=endpoints)
    p.add_argument("task_id")
    p.add_argument("--slug")
    p.set_defaults(fn=cmd_wait)

    p = sub.add_parser("get", help="print a task object")
    p.add_argument("endpoint", choices=endpoints)
    p.add_argument("task_id")
    p.set_defaults(fn=cmd_get)

    p = sub.add_parser("list", help="list the newest tasks of an endpoint")
    p.add_argument("endpoint", choices=endpoints)
    p.add_argument("--limit", type=int, default=10)
    p.set_defaults(fn=cmd_list)

    sub.add_parser("pending", help="ledger tasks without a final status").set_defaults(fn=cmd_pending)
    sub.add_parser("resume", help="wait for and download every pending task").set_defaults(fn=cmd_resume)
    sub.add_parser("ledger", help="credit spending summary").set_defaults(fn=cmd_ledger)

    p = sub.add_parser("news", help="Meshy releases since the offline docs copy (run before a batch)")
    p.add_argument("--update", action="store_true", help="also refresh tools/meshy/meshy-docs.txt")
    p.set_defaults(fn=cmd_news)

    p = sub.add_parser("library", help="search the preset animation library")
    p.add_argument("search", nargs="*", help="words that must all appear")
    p.add_argument("--category", help="WalkAndRun, BodyMovements, DailyActions, Fighting, Dancing")
    p.add_argument("--refresh", action="store_true")
    p.set_defaults(fn=cmd_library)

    args = parser.parse_args()
    args.fn(args)


if __name__ == "__main__":
    main()
