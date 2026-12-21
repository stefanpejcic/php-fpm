#!/usr/bin/env python3
"""Daily check for upstream changes that need a hand in this repo (run by .github/workflows/watch.yml).

Supported PHP versions need nothing: the nightly build picks up new releases from the official images.
What does need a change here, and what this opens for it:

  php.net security release                                issue (the php-builder PR closes it)
  new php.net release of a version built from source      PR: build/src/sources.txt (release + sha256)
  php-builder patches changed for a source-built version  PR: build/src/php-builder.ref
  new PHP minor on php.net                                issue: add it to versions.txt
  supported version reaches EOL within 30 days            issue: move it to the source build

Every PR branch gets a build-and-test run of the versions it touches (build.yml on a branch never publishes).
Nothing is opened twice: issues are matched by title (closed ones too), PRs by branch.
DRY_RUN=1 only prints what it would do. Needs GH_TOKEN (gh) and a checkout of main with push rights.
"""
import datetime as dt
import json
import os
import re
import subprocess
import sys
import time
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DRY = os.environ.get("DRY_RUN") == "1"
LABEL = "php-watch"
PHP_BUILDER = "shivammathur/php-builder"
SECURITY_DAYS = 14   # security releases older than this are not reported (first run, missed runs)
EOL_WARN_DAYS = 30
TODAY = dt.date.today()
OPENED = {}   # title -> number of the issues this run opened (search doesn't find them yet)


def log(*a):
    print(*a, flush=True)


def sh(*args, check=True):
    r = subprocess.run(args, cwd=ROOT, text=True, capture_output=True)
    if check and r.returncode != 0:
        raise RuntimeError(f"{' '.join(args)} failed: {r.stderr.strip() or r.stdout.strip()}")
    return r.stdout.strip()


def gh(*args, check=True):
    return sh("gh", *args, check=check)


def gh_json(*args):
    return json.loads(gh(*args) or "null")


def http_json(url):
    req = urllib.request.Request(url, headers={"User-Agent": "php-fpm-release-watch"})
    for i in range(3):
        try:
            with urllib.request.urlopen(req, timeout=30) as r:
                return json.load(r)
        except Exception as e:  # noqa: BLE001 - retried, then raised
            if i == 2:
                raise
            log(f"  {url}: {e}, retrying")
            time.sleep(10 * (i + 1))


def vtuple(v):
    return tuple(int(x) for x in re.findall(r"\d+", v))


def php_date(s):  # "17 Dec 2026"
    return dt.datetime.strptime(s.strip(), "%d %b %Y").date()


# ---------------------------------------------------------------------------
# repo state
# ---------------------------------------------------------------------------
def read_versions():
    out = {}
    for line in open(os.path.join(ROOT, "versions.txt")):
        f = line.split()
        if f and not f[0].startswith("#"):
            out[f[0]] = f[1]
    return out


def read_sources():
    out = {}
    for line in open(os.path.join(ROOT, "build/src/sources.txt")):
        f = line.split()
        if f and not f[0].startswith("#"):
            out[f[0]] = f[1]
    return out


def pinned_ref():
    for line in open(os.path.join(ROOT, "build/src/php-builder.ref")):
        if line.strip() and not line.startswith("#"):
            return line.strip()
    raise RuntimeError("no commit in build/src/php-builder.ref")


REPO = os.environ.get("GITHUB_REPOSITORY") or gh("repo", "view", "--json", "nameWithOwner", "-q", ".nameWithOwner")


# ---------------------------------------------------------------------------
# issues and PRs
# ---------------------------------------------------------------------------
def find_issue(title, state="all"):
    found = gh_json("issue", "list", "--state", state, "--label", LABEL, "--limit", "100",
                    "--search", f'"{title}" in:title', "--json", "number,title,state")
    return next((i for i in found if i["title"] == title), None)


def ensure_label():
    if not DRY:
        gh("label", "create", LABEL, "--color", "777bb4", "--force",
           "--description", "Opened by the PHP release watcher (watch.yml)")


def open_issue(title, body):
    old = find_issue(title)
    if old:
        log(f"  issue exists: #{old['number']} ({old['state'].lower()}) {title}")
        return
    if DRY:
        log(f"  [dry run] would open issue: {title}\n{body}\n")
        return
    url = gh("issue", "create", "--title", title, "--body", body, "--label", LABEL)
    OPENED[title] = int(url.rstrip("/").rsplit("/", 1)[-1])
    log(f"  opened {url}")


def open_pr(branch, title, body, change, versions, supersede_prefix=None):
    """change(): edits files in the work tree. versions: what build.yml builds and tests on the branch."""
    seen = gh_json("pr", "list", "--head", branch, "--state", "all", "--json", "number,state")
    if seen:
        log(f"  PR for {branch} exists: #{seen[0]['number']} ({seen[0]['state'].lower()})")
        return
    if find_issue(title):   # opened as an issue before, because the PR could not be created
        log(f"  issue for {branch} exists, not opening the PR again")
        return
    if DRY:
        log(f"  [dry run] would open PR {branch}: {title} (build: {versions})\n{body}\n")
        return
    sh("git", "switch", "-q", "-C", branch, "origin/main")
    try:
        change()
        sh("git", "-c", "user.name=github-actions[bot]",
           "-c", "user.email=41898282+github-actions[bot]@users.noreply.github.com",
           "commit", "-q", "-am", title)
        sh("git", "push", "-q", "-f", "origin", branch)
    finally:
        sh("git", "switch", "-q", "main")
    gh("workflow", "run", "build.yml", "--ref", branch, "-f", f"versions={versions}")
    time.sleep(10)
    runs = gh_json("run", "list", "--workflow", "build.yml", "--branch", branch, "--limit", "1", "--json", "url")
    if runs:
        body += f"\n\nBuild and test of {versions} on this branch: {runs[0]['url']}"
    try:
        url = gh("pr", "create", "--base", "main", "--head", branch, "--title", title, "--body", body, "--label", LABEL)
    except RuntimeError as e:
        # needs "Allow GitHub Actions to create and approve pull requests" (Settings -> Actions -> General)
        log(f"  could not open the PR ({e}), opening an issue instead")
        open_issue(title, body + f"\n\n---\nThe branch is ready: https://github.com/{REPO}/compare/main...{branch}?expand=1"
                   "\n(Actions may not open pull requests in this repo: Settings → Actions → General → "
                   "*Allow GitHub Actions to create and approve pull requests*.)")
        return
    log(f"  opened {url}")
    if supersede_prefix:
        number = url.rstrip("/").rsplit("/", 1)[-1]
        for pr in gh_json("pr", "list", "--state", "open", "--json", "number,headRefName"):
            if pr["headRefName"].startswith(supersede_prefix) and pr["headRefName"] != branch:
                gh("pr", "close", str(pr["number"]), "--delete-branch", "--comment", f"Superseded by #{number}.")
                log(f"  closed #{pr['number']}, superseded")


# ---------------------------------------------------------------------------
# checks
# ---------------------------------------------------------------------------
def check_source_releases(versions, sources):
    """A source-built version got a new php.net release: bump its line in sources.txt."""
    log("== new releases of source-built versions")
    for minor, base in versions.items():
        if not base.startswith("src:"):
            continue
        rel = http_json(f"https://www.php.net/releases/index.php?json&version={minor}")
        new, cur = rel.get("version", ""), sources.get(minor, "")
        if not new or vtuple(new) <= vtuple(cur or "0"):
            log(f"  {minor}: {cur} is the latest")
            continue
        xz = next((s for s in rel.get("source", []) if s["filename"].endswith(".tar.xz")), None)
        if not xz or not xz.get("sha256"):
            log(f"  {minor}: {new} has no tar.xz sha256 on php.net yet")
            continue
        log(f"  {minor}: {cur} -> {new}")

        def change(minor=minor, new=new, sha=xz["sha256"]):
            p = os.path.join(ROOT, "build/src/sources.txt")
            text = open(p).read()
            text = re.sub(rf"(?m)^{re.escape(minor)}\s+\S+\s+\S+$", f"{minor}   {new}   {sha}", text)
            open(p, "w").write(text)

        tags = ", ".join(rel.get("tags") or []) or "none"
        body = (f"php.net released **PHP {new}** on {rel.get('date')} (tags: {tags}), `{minor}` is built from "
                f"source and still uses {cur}.\n\n"
                f"- `build/src/sources.txt`: {minor} → {new}, sha256 `{xz['sha256']}` (php.net)\n"
                f"- changes: https://www.php.net/ChangeLog-{minor.split('.')[0]}.php#{new}\n\n"
                "php-builder patches that are already part of the new release no longer apply and fail the build: "
                "then the php-builder ref needs a bump as well.")
        open_pr(f"auto/php-{new}", f"PHP {new}: update the source build", body, change, minor)


def patch_trees(ref):
    return {e["name"]: e["sha"] for e in gh_json("api", f"repos/{PHP_BUILDER}/contents/config/patches?ref={ref}")
            if e["type"] == "dir"}


def series(ref, minor):
    raw = gh("api", "-H", "Accept: application/vnd.github.raw",
             f"repos/{PHP_BUILDER}/contents/config/patches/{minor}/series?ref={ref}", check=False)
    return [l.strip() for l in raw.splitlines() if l.strip() and not l.startswith("#")]


def check_php_builder(versions):
    """php-builder changed the patch series of a source-built version: bump build/src/php-builder.ref."""
    log("== php-builder")
    old = pinned_ref()
    head = gh_json("api", f"repos/{PHP_BUILDER}/commits/main")
    new, new_date = head["sha"], head["commit"]["committer"]["date"][:10]
    if new == old:
        log("  pinned ref is php-builder main")
        return
    a, b = patch_trees(old), patch_trees(new)
    src = [m for m, base in versions.items() if base.startswith("src:")]
    changed = [m for m in src if a.get(m) != b.get(m)]
    if not changed:
        log(f"  {new[:7]}: nothing changed for {' '.join(src)}")
        return
    log(f"  {old[:7]} -> {new[:7]}: {' '.join(changed)}")
    # Patch names are truncated subjects and php-builder renumbers and retitles them, so the PR lists what can be
    # compared reliably: the patch count and the advisories named in the series
    ids = lambda names: {x.upper() for n in names for x in re.findall(r"GHSA(?:-[2-9cfghjmpqrvwx]{4}){3}|CVE-\d{4}-\d{4,}", n, re.I)}
    lines = ["| Version | Patches | Advisories new in the series |", "|---|---|---|"]
    for m in changed:
        a_s, b_s = series(old, m), series(new, m)
        fresh = sorted(ids(b_s) - ids(a_s))
        lines.append(f"| {m} | {len(a_s)} → {len(b_s)} | {', '.join(fresh) or '-'} |")
    issues = {i["title"]: i["number"] for i in
              gh_json("issue", "list", "--state", "open", "--label", LABEL, "--limit", "100", "--json", "number,title")}
    issues.update(OPENED)
    closes = []
    for title, number in sorted(issues.items(), key=lambda x: x[1]):
        m = re.match(r"PHP security releases? of (\d{4}-\d{2}-\d{2})", title)
        if m and m.group(1) <= new_date:
            closes.append(f"Closes #{number}")

    def change():
        p = os.path.join(ROOT, "build/src/php-builder.ref")
        text = open(p).read()   # read before opening for writing, which empties the file
        open(p, "w").write(text.replace(old, new))

    body = (f"[php-builder](https://github.com/{PHP_BUILDER}) main ({new[:7]}, {new_date}) changed the patch series "
            f"of {', '.join(changed)}: https://github.com/{PHP_BUILDER}/compare/{old}...{new}\n\n" + "\n".join(lines)
            + ("\n\n" + "\n".join(closes) if closes else ""))
    open_pr(f"auto/php-builder-{new[:7]}", f"Bump php-builder to {new[:7]} ({', '.join(changed)})", body, change,
            " ".join(changed), supersede_prefix="auto/php-builder-")


def check_security_releases(versions):
    """php.net security release: the EOL versions need the backports, which come with the next php-builder bump."""
    log("== php.net security releases")
    by_date = {}
    for major in sorted({v.split(".")[0] for v in versions}):
        for ver, rel in http_json(f"https://www.php.net/releases/index.php?json&version={major}&max=30").items():
            d = php_date(rel["date"])
            if "security" in (rel.get("tags") or []) and (TODAY - d).days <= SECURITY_DAYS:
                by_date.setdefault(d, []).append(ver)
    src = [m for m, base in versions.items() if base.startswith("src:")]
    for d, vers in sorted(by_date.items()):
        vers.sort(key=vtuple, reverse=True)
        links = "\n".join(f"- [PHP {v}](https://www.php.net/releases/{v.replace('.', '_')}.php) · "
                          f"[ChangeLog](https://www.php.net/ChangeLog-{v.split('.')[0]}.php#{v})" for v in vers)
        body = (f"php.net released security fixes on {d}:\n\n{links}\n\n"
                "- **Supported versions**: nothing to do, the nightly build picks them up as soon as the official "
                "`php` images have them (check the PHP column of the README table).\n"
                f"- **Source-built versions** ({', '.join(src)}): the fixes have to be backported. The watcher opens a "
                "PR bumping `build/src/php-builder.ref` when php-builder has them, and that PR closes this issue. If "
                "php-builder is slow, a fix can go in `patches/<version>/` (see patches/README.md).\n\n"
                "Advisories: https://github.com/php/php-src/security/advisories")
        log(f"  {d}: {' '.join(vers)}")
        open_issue(f"PHP security releases of {d}: {', '.join(vers)}", body)


def check_new_minors(versions):
    log("== new PHP versions")
    supported = http_json("https://www.php.net/releases/index.php?json&version=8").get("supported_versions") or []
    top = max(versions, key=vtuple)
    for m in supported:
        if m in versions or vtuple(m) < vtuple(top):
            continue
        log(f"  {m} is not in versions.txt")
        open_issue(f"PHP {m} is out: add it to versions.txt",
                   f"php.net lists PHP {m} as supported, `versions.txt` doesn't have it yet.\n\n"
                   f"```\n{m}   {m}-fpm-trixie     -                    2\n```\n\n"
                   f"Check that `php:{m}-fpm-trixie` exists on Docker Hub first (or use an RC tag as fallback), and "
                   "that the default extensions build for it (the README table shows missing ones).")


def check_eol(versions):
    log("== upcoming EOL")
    cycles = {c["cycle"]: c for c in http_json("https://endoflife.date/api/php.json")}
    for m, base in versions.items():
        eol = (cycles.get(m) or {}).get("eol")
        if base.startswith("src:") or not isinstance(eol, str):
            continue
        days = (dt.date.fromisoformat(eol) - TODAY).days
        if days > EOL_WARN_DAYS:
            continue
        log(f"  {m}: EOL {eol}")
        rel = http_json(f"https://www.php.net/releases/index.php?json&version={m}")
        xz = next((s for s in rel.get("source", []) if s["filename"].endswith(".tar.xz")), {})
        open_issue(f"PHP {m} reaches end of life on {eol}: move it to the source build",
                   f"PHP {m} gets no more php.net releases after {eol}, and the official `php:{m}` images stop "
                   "being rebuilt. Move it to the source build like the other EOL versions:\n\n"
                   f"- `versions.txt`: `{m}   src:trixie         -                    2`\n"
                   f"- `build/src/sources.txt`: `{m}   {rel.get('version')}   {xz.get('sha256', '<sha256>')}` "
                   "(latest release now, a later one gets its own PR from the watcher)\n"
                   "- README: the EOL version range in the intro and in *Security patches for EOL PHP*")


def main():
    versions, sources = read_versions(), read_sources()
    ensure_label()
    failed = []
    # security releases first: the php-builder PR closes the issues they open
    for check, args in ((check_security_releases, (versions,)), (check_source_releases, (versions, sources)),
                        (check_php_builder, (versions,)), (check_new_minors, (versions,)),
                        (check_eol, (versions,))):
        try:
            check(*args)
        except Exception as e:  # noqa: BLE001 - one failing source doesn't stop the other checks
            log(f"!!! {check.__name__}: {e}")
            failed.append(check.__name__)
    if failed:
        sys.exit(f"failed: {', '.join(failed)}")


if __name__ == "__main__":
    main()
