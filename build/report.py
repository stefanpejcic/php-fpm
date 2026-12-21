#!/usr/bin/env python3
"""Merge this run's build/scan results into status.json and render the README status and backports tables.

Usage: report.py <artifacts-dir>
  <artifacts-dir>/scan-<v>/scan.json           written by the scan job
  <artifacts-dir>/digest-<v>-<arch>/<arch>.seconds   build duration from the build job
  <artifacts-dir>/digest-<v>-<arch>/<arch>.startup_ms   test.sh: ms from `docker run` until port 9000 accepts
Versions not built in this run keep their previous row.

For the source builds (5.6-8.0) scan.json also lists the patches in the image. The ones named after a
PHP security advisory (GHSA-... or CVE-...) are kept in the row as "backports": the advisory, its CVE
(looked up once on github.com/php/php-src), the patch and the day it first shipped. The vulnerability
feed on openpanel.com reads them to mark those CVEs as patched in our build.
"""
import json
import os
import re
import sys
import urllib.request
from datetime import date, datetime, timezone

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STATUS = os.path.join(ROOT, "status.json")
README = os.path.join(ROOT, "README.md")
IMAGE = os.environ.get("IMAGE", "openpanel/php-fpm")
START, END = "<!-- status:start -->", "<!-- status:end -->"
BP_START, BP_END = "<!-- backports:start -->", "<!-- backports:end -->"


def get_json(url):
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "php-fpm-status"})
        with urllib.request.urlopen(req, timeout=20) as r:
            return json.load(r)
    except Exception as e:  # network hiccups must not break the report
        print(f"warning: {url}: {e}", file=sys.stderr)
        return None


# GHSA ids use only these letters, so "Fix-GHSA-ghsa-v8xr-..." still finds the right id
GHSA_RE = re.compile(r"GHSA-[2-9cfghjmpqrvwx]{4}-[2-9cfghjmpqrvwx]{4}-[2-9cfghjmpqrvwx]{4}", re.I)
CVE_RE = re.compile(r"CVE-\d{4}-\d{4,}", re.I)


def advisory_cve(ghsa):
    """CVE of a php-src security advisory, None when it has none or the lookup fails"""
    token = os.environ.get("GH_TOKEN") or os.environ.get("GITHUB_TOKEN")
    try:
        req = urllib.request.Request(f"https://api.github.com/repos/php/php-src/security-advisories/{ghsa}",
                                     headers={"User-Agent": "php-fpm-status", "Accept": "application/vnd.github+json",
                                              **({"Authorization": f"Bearer {token}"} if token else {})})
        with urllib.request.urlopen(req, timeout=20) as r:
            return json.load(r).get("cve_id") or None
    except Exception as e:
        print(f"warning: advisory {ghsa}: {e}", file=sys.stderr)
        return None


def backports(patches, prev, today):
    """security fixes in an image: [{id, cve, patch, since}], keeping the first day each one shipped.
    A line of the image's patch list is "<patch>\t<GHSA/CVE ids it fixes>"; older images list only the patch,
    then the ids in its file name are used."""
    old = {b["id"]: b for b in prev or []}
    found = {}  # id -> patch, first patch wins
    for line in patches:
        label, _, ids = line.partition("\t")
        text = ids if "\t" in line else label.rsplit("/", 1)[-1]
        for g in GHSA_RE.findall(text):
            found.setdefault("GHSA-" + g[5:].lower(), label)
        if "\t" in line or not GHSA_RE.search(text):
            for c in CVE_RE.findall(text):
                found.setdefault(c.upper(), label)
    out = {}
    for i, label in found.items():
        b = {"id": i, "patch": label, "since": old.get(i, {}).get("since") or today}
        cve = i if i.startswith("CVE-") else old.get(i, {}).get("cve") or advisory_cve(i)
        if cve:
            b["cve"] = cve
        out[i] = b
    # a CVE listed next to its GHSA is the same fix
    covered = {b["cve"] for b in out.values() if b["id"].startswith("GHSA-") and b.get("cve")}
    out = {i: b for i, b in out.items() if not (i.startswith("CVE-") and i in covered)}
    return sorted(out.values(), key=lambda b: (b["since"], b["patch"]))


def versions():
    with open(os.path.join(ROOT, "versions.txt")) as f:
        return [l.split()[0] for l in f if l.strip() and not l.startswith("#")]


def mb(n):
    return f"{n / 1024 / 1024:.0f} MB" if n else "-"


def version_ranges(vs, order):
    """["7.0", "7.1", "7.2", "8.0"] -> "7.0 – 7.2, 8.0" (runs of consecutive versions in versions.txt order)"""
    idx = sorted(order.index(v) for v in vs)
    runs, out = [], []
    for i in idx:
        if runs and i == runs[-1][-1] + 1:
            runs[-1].append(i)
        else:
            runs.append([i])
    for r in runs:
        a, b = order[r[0]], order[r[-1]]
        out.append(a if a == b else (f"{a}, {b}" if len(r) == 2 else f"{a} – {b}"))
    return ", ".join(out)


def backports_table(status, order):
    """one row per advisory: CVE, GHSA, the tags that carry the fix and the day it first shipped"""
    rows = {}
    for v, r in status.items():
        for b in r.get("backports") or []:
            e = rows.setdefault(b["id"], {"cve": b.get("cve"), "versions": set(), "since": b["since"]})
            e["versions"].add(v)
            e["cve"] = e["cve"] or b.get("cve")
            e["since"] = min(e["since"], b["since"])
    if not rows:
        return "_No backported advisories yet._"
    lines = [
        f"<details>\n<summary><b>{len(rows)} advisories</b> backported to the EOL tags (click to expand)</summary>\n",
        "| CVE | PHP advisory | Fixed in tags | Shipped since |",
        "|---|---|---|---|",
    ]
    def order_key(kv):  # newest first, then CVE by year/number, advisories without a CVE last
        i, e = kv
        n = tuple(int(x) for x in e["cve"].split("-")[1:]) if e["cve"] else (0, 0)
        return (e["since"], bool(e["cve"]), n, i)

    for i, e in sorted(rows.items(), key=order_key, reverse=True):
        cve = f"[{e['cve']}](https://www.cve.org/CVERecord?id={e['cve']})" if e["cve"] else "-"
        ghsa = f"[{i}](https://github.com/php/php-src/security/advisories/{i})" if i.startswith("GHSA-") else "-"
        lines.append(f"| {cve} | {ghsa} | {version_ranges(e['versions'], order)} | {e['since']} |")
    return "\n".join(lines) + "\n\n</details>"


def main(art):
    status = {}
    if os.path.exists(STATUS):
        with open(STATUS) as f:
            status = json.load(f)

    eol = {c["cycle"]: c for c in (get_json("https://endoflife.date/api/php.json") or [])}
    vs = versions()

    for v in vs:
        row = status.get(v, {})

        scan = os.path.join(art, f"scan-{v}", "scan.json")
        if os.path.exists(scan):
            with open(scan) as f:
                data = json.load(f)
            patches = data.pop("patches", None)
            row.update(data)
            if patches:
                row["backports"] = backports(patches, row.get("backports"), date.today().isoformat())
            elif patches is not None:
                row.pop("backports", None)  # an official image again

        for arch in ("amd64", "arm64"):
            sec = os.path.join(art, f"digest-{v}-{arch}", f"{arch}.seconds")
            if os.path.exists(sec):
                with open(sec) as f:
                    row.setdefault("build_seconds", {})[arch] = int(f.read().strip() or 0)
            ms = os.path.join(art, f"digest-{v}-{arch}", f"{arch}.startup_ms")
            if os.path.exists(ms):
                with open(ms) as f:
                    row.setdefault("startup_ms", {})[arch] = int(f.read().strip() or 0)

        tag = get_json(f"https://hub.docker.com/v2/repositories/{IMAGE}/tags/{v}")
        if tag:
            row["pushed"] = tag.get("last_pushed") or tag.get("last_updated")
            row["size"] = {i["architecture"]: i["size"] for i in tag.get("images", [])
                           if i.get("architecture") in ("amd64", "arm64")}

        c = eol.get(v)
        if c:
            row["php_support"] = c.get("support")
            row["php_eol"] = c.get("eol")
        status[v] = row

    status = {v: status[v] for v in vs if v in status}
    with open(STATUS, "w") as f:
        json.dump(status, f, indent=2, sort_keys=True)
        f.write("\n")

    today = date.today().isoformat()

    def php_state(r):
        e, s = r.get("php_eol"), r.get("php_support")
        if not isinstance(e, str):
            return "🧪 pre-release" if re.search(r"(RC|alpha|beta)", r.get("php", "")) or r.get("size") else "-"
        if e < today:
            return f"⛔ EOL {e[:7]}"
        if isinstance(s, str) and s < today:
            return f"🟡 security until {e[:7]}"
        return f"🟢 active until {s[:7] if isinstance(s, str) else e[:7]}"

    def vulns(r):
        t = r.get("vulns")
        if not t:
            return "-", "-"
        total = f"{t['CRITICAL']} / {t['HIGH']} / {t['MEDIUM']} / {t['LOW']}"
        fc, fh = r["fixable"]["CRITICAL"], r["fixable"]["HIGH"]
        if r.get("debian_eol"):
            fix = "⛔ Debian EOL, no updates"
        else:
            fix = "✅ none" if fc + fh == 0 else f"⚠️ {fc} critical, {fh} high"
        return total, fix

    lines = [
        "| Tag | PHP | Debian | PHP support | Download amd64 / arm64 | Ready in amd64 / arm64 | Built (UTC) | Build time | Vulns C / H / M / L | Fixable C/H | Extensions |",
        "|---|---|---|---|---|---|---|---|---|---|---|",
    ]
    for v, r in status.items():
        size = r.get("size", {})
        pushed = (r.get("pushed") or "-")[:16].replace("T", " ")
        bs = r.get("build_seconds", {})
        btime = " / ".join(f"{bs[a] // 60}m{bs[a] % 60:02d}s" for a in ("amd64", "arm64") if a in bs) or "-"
        su = r.get("startup_ms", {})
        ready = " / ".join(f"{su[a] / 1000:.2f} s" if a in su else "-" for a in ("amd64", "arm64")) if su else "-"
        total, fix = vulns(r)
        missing = r.get("missing_extensions") or []
        ext = "✅ all" if not missing and "php" in r else ("⚠️ missing " + ", ".join(missing) if missing else "-")
        lines.append(
            f"| `{IMAGE}:{v}` | {r.get('php', '-')} | {r.get('debian', '-')} | {php_state(r)} | "
            f"{mb(size.get('amd64'))} / {mb(size.get('arm64'))} | {ready} | {pushed} | {btime} | {total} | {fix} | {ext} |"
        )
    stamp = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M UTC")
    table = "\n".join(lines) + f"\n\n_Updated automatically by the build workflow, last run {stamp}._"

    with open(README) as f:
        readme = f.read()
    readme = re.sub(re.escape(START) + r".*?" + re.escape(END), lambda m: START + "\n" + table + "\n" + END, readme, flags=re.S)
    bp = backports_table(status, vs)
    readme = re.sub(re.escape(BP_START) + r".*?" + re.escape(BP_END), lambda m: BP_START + "\n" + bp + "\n" + BP_END, readme, flags=re.S)
    with open(README, "w") as f:
        f.write(readme)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "artifacts")
