# PHP-FPM Docker images, PHP 5.6 to 8.6

[![Build](https://github.com/stefanpejcic/php-fpm/actions/workflows/build.yml/badge.svg)](https://github.com/stefanpejcic/php-fpm/actions/workflows/build.yml)
[![Docker Pulls](https://img.shields.io/docker/pulls/openpanel/php-fpm)](https://hub.docker.com/r/openpanel/php-fpm)
[![Platforms](https://img.shields.io/badge/platforms-linux%2Famd64%20%7C%20linux%2Farm64-blue)](https://hub.docker.com/r/openpanel/php-fpm/tags)
[![PHP](https://img.shields.io/badge/PHP-5.6%20%E2%80%93%208.6-777bb4)](#tags)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)

Slim, fast-starting **PHP-FPM images on Debian 13**, one tag per PHP version, **amd64 + arm64**, **rebuilt every night**.
EOL versions (5.6 – 8.2) are compiled from source with **security backports**.
Used by [OpenPanel](https://openpanel.com); works with Docker, Compose, Podman (rootless too) and Kubernetes.

```bash
docker run -d --name php -m 512m -v ./site:/var/www/html -p 9000:9000 openpanel/php-fpm:8.4
```

**Highlights**

- ⚡ Ready in ~0.2 s, measured on every build (*Ready in* in the [table](#tags)): no init system, no cron, no `chown -R`
- 📦 ~70–90 MB download, no compiler toolchain
- 🧮 FPM pool auto-sized from the container memory limit
- 🧩 20+ extensions, Composer, `phpaddmod imagick` for more
- 🛡️ Old PHP still patched, every build tested and Trivy-scanned

## Contents

[Tags](#tags) · [Quick start](#quick-start) · [Extensions](#extensions) · [Configuration](#configuration) · [Pool sizing](#pool-sizing) · [Webservers](#webservers) · [EOL PHP patches](#security-patches-for-eol-php) · [Backported CVEs](#backported-cves) · [FAQ](#faq) · [Building](#building)

## Tags

`openpanel/php-fpm:<version>`, each tag is multi-arch and follows the latest patch release of that PHP version. There is **no `latest` tag** on purpose: pin your version.

The table is updated by every build:

<!-- status:start -->
| Tag | PHP | Debian | PHP support | Download amd64 / arm64 | Ready in amd64 / arm64 | Built (UTC) | Build time | Vulns C / H / M / L | Fixable C/H | Extensions |
|---|---|---|---|---|---|---|---|---|---|---|
| `openpanel/php-fpm:5.6` | 5.6.40 | 13 (trixie) | ⛔ EOL 2018-12 | 77 MB / 78 MB | 0.16 s / 0.15 s | 2027-01-01 09:15 | 4m32s / 5m28s | 1 / 29 / 113 / 95 | ✅ none | ✅ all |
| `openpanel/php-fpm:7.0` | 7.0.33 | 13 (trixie) | ⛔ EOL 2019-01 | 76 MB / 76 MB | 0.19 s / 0.16 s | 2027-01-01 09:15 | 5m59s / 5m34s | 1 / 29 / 113 / 95 | ✅ none | ✅ all |
| `openpanel/php-fpm:7.1` | 7.1.33 | 13 (trixie) | ⛔ EOL 2019-12 | 76 MB / 76 MB | 0.22 s / 0.16 s | 2027-01-01 09:15 | 7m06s / 5m59s | 1 / 29 / 113 / 95 | ✅ none | ✅ all |
| `openpanel/php-fpm:7.2` | 7.2.34 | 13 (trixie) | ⛔ EOL 2020-11 | 77 MB / 77 MB | 0.22 s / 0.39 s | 2027-01-01 09:15 | 8m07s / 5m45s | 1 / 29 / 113 / 95 | ✅ none | ✅ all |
| `openpanel/php-fpm:7.3` | 7.3.33 | 13 (trixie) | ⛔ EOL 2021-12 | 77 MB / 77 MB | 0.22 s / 0.15 s | 2027-01-01 09:15 | 4m58s / 5m35s | 1 / 29 / 113 / 95 | ✅ none | ✅ all |
| `openpanel/php-fpm:7.4` | 7.4.33 | 13 (trixie) | ⛔ EOL 2022-11 | 75 MB / 75 MB | 0.53 s / 0.15 s | 2027-01-01 09:15 | 4m43s / 6m02s | 1 / 29 / 113 / 95 | ✅ none | ✅ all |
| `openpanel/php-fpm:8.0` | 8.0.30 | 13 (trixie) | ⛔ EOL 2023-11 | 76 MB / 76 MB | 0.34 s / 0.31 s | 2027-01-01 09:15 | 6m55s / 6m02s | 1 / 29 / 113 / 95 | ✅ none | ✅ all |
| `openpanel/php-fpm:8.1` | 8.1.34 | 13 (trixie) | ⛔ EOL 2025-12 | 86 MB / 85 MB | 0.18 s / 0.12 s | 2027-01-01 09:15 | 7m39s / 6m06s | 1 / 29 / 113 / 95 | ✅ none | ✅ all |
| `openpanel/php-fpm:8.2` | 8.2.37 | 13 (trixie) | ⛔ EOL 2026-12 | 87 MB / 86 MB | 0.25 s / 0.41 s | 2027-01-01 09:15 | 5m42s / 8m40s | 1 / 29 / 113 / 95 | ✅ none | ✅ all |
| `openpanel/php-fpm:8.3` | 8.3.38 | 13 (trixie) | 🟡 security until 2027-12 | 87 MB / 86 MB | 0.24 s / 0.35 s | 2027-01-01 09:15 | 2m10s / 3m05s | 1 / 29 / 113 / 95 | ✅ none | ✅ all |
| `openpanel/php-fpm:8.4` | 8.4.29 | 13 (trixie) | 🟡 security until 2028-12 | 90 MB / 89 MB | 0.22 s / 0.18 s | 2027-01-01 09:15 | 3m09s / 3m21s | 1 / 29 / 113 / 95 | ✅ none | ✅ all |
| `openpanel/php-fpm:8.5` | 8.5.14 | 13 (trixie) | 🟢 active until 2027-12 | 92 MB / 91 MB | 0.25 s / 0.19 s | 2027-01-01 09:15 | 3m33s / 4m08s | 1 / 29 / 113 / 95 | ✅ none | ✅ all |
| `openpanel/php-fpm:8.6` | 8.6.1 | 13 (trixie) | 🟢 active until 2028-12 | 92 MB / 91 MB | 0.21 s / 0.18 s | 2027-01-01 09:15 | 3m31s / 3m49s | 1 / 29 / 113 / 95 | ✅ none | ✅ all |

_Updated automatically by the build workflow, last run 2027-01-01 09:16 UTC._
<!-- status:end -->
<details>
<summary>What the columns mean</summary>

- **PHP support**: upstream php.net support. ⛔ EOL versions are built from source with [backports](#security-patches-for-eol-php).
- **Ready in**: time from `docker run` until php-fpm accepts connections on port 9000, measured by [`test.sh`](test.sh) on the GitHub runner (includes Docker creating and starting the container).
- **Vulns C / H / M / L**: [Trivy](https://trivy.dev) findings (critical / high / medium / low) in the image's Debian packages (amd64). PHP itself is built from source, so PHP CVEs are not counted here.
- **Fixable C/H**: critical/high findings with a Debian fix available; normally the next nightly build picks them up.
- **Extensions**: whether every default extension loaded in the test.
- Full findings: *Security → Code scanning* and each workflow run's summary.

</details>

## Quick start

**Docker**

```bash
docker run -d --name php -m 512m -v ./site:/var/www/html -p 9000:9000 openpanel/php-fpm:8.4
```

Then point your webserver's FastCGI to `php:9000` ([examples](#webservers)).

**Docker Compose**: full PHP-FPM + nginx example in [`examples/`](examples/) (`cd examples && docker compose up -d`, open http://localhost:8080).

```yaml
services:
  php:
    image: openpanel/php-fpm:8.4
    volumes:
      - ./site:/var/www/html
      - ./php.ini:/usr/local/etc/php/php.ini:ro   # optional
    deploy:
      resources:
        limits:
          memory: 1G                              # the FPM pool is sized from this
```

**Podman** (rootless works: files written by PHP belong to your host user)

```bash
podman run -d --name php -m 512m -v ./site:/var/www/html:Z -p 9000:9000 docker.io/openpanel/php-fpm:8.4
```

## Extensions

**Enabled by default:**
`apcu` `bcmath` `calendar` `exif` `ftp` `gd` `gettext` `igbinary` `intl` `msgpack` `mysqli` `opcache` `pcntl` `pdo_mysql` `pdo_pgsql` `pgsql` `redis` `sodium` `tidy` `uuid` `yaml` `zip`
plus everything built into PHP (`curl`, `mbstring`, `openssl`, `pdo_sqlite`, `xml`...). `gd` has jpeg, png, webp, freetype, and avif on 8.1+.

**Add more** (anything [install-php-extensions](https://github.com/mlocati/docker-php-extension-installer) supports):

```bash
docker exec php phpaddmod imagick soap    # install and enable
docker exec php phpdelmod imagick         # disable
docker exec php kill -USR2 1              # reload php-fpm
```

Runtime installs are lost when the container is recreated. For a permanent set, build `FROM openpanel/php-fpm:8.4` and run `phpaddmod` there.

**Tools:** `composer` (2.2 LTS on PHP < 7.2), `install-php-extensions`, `curl`, `unzip`, `less`, `ps`.

## Configuration

| What | How |
|---|---|
| php.ini | mount `/usr/local/etc/php/php.ini`, snippets in `/usr/local/etc/php/conf.d/*.ini` |
| Document root | `/var/www/html` |
| Listen | port `9000`, or a unix socket via `PHPFPM_LISTEN` |
| Pool user | `root` (default), or `APP_USER=www-data` |
| Logs | stderr (`docker logs`), no access log |
| Health check | FastCGI `/ping` → `pong`, status at `/status/php-fpm` |
| ionCube | mount the loader at `/usr/local/lib/php/extensions/ioncube_loader.so` + an ini with `zend_extension=` pointing to it |
| WP-CLI | mount `wp-cli.phar` at `/usr/local/bin/wp`, run `docker exec php wp --allow-root ...` |

**Environment variables**

| Variable | Default | Meaning |
|---|---|---|
| `APP_USER` / `APP_GROUP` | `root` | user the workers run as |
| `PHPFPM_LISTEN` | `port` | `port` (:9000), `socket` (`/run/php/php-fpm-X.Y/www.sock`), or a custom port / socket path |
| `PHPFPM_STOP_TIMEOUT` | `60` | seconds running requests get to finish when the container stops |
| `PHPFPM_PM` | `dynamic` | `dynamic`, `static` or `ondemand` |
| `PHPFPM_MAX_REQUESTS` | `500` | recycle a worker after N requests |
| `PHPFPM_WORKER_MB` | `64` | average RAM per worker (pool formula) |
| `PHPFPM_RESERVE_MB` | `64` | RAM kept for master + opcache |
| `PHPFPM_MAX_CHILDREN_CAP` | `256` | upper limit for `pm.max_children` |
| `PHPFPM_MAX_CHILDREN`, `PHPFPM_START_SERVERS`, `PHPFPM_MIN_SPARE_SERVERS`, `PHPFPM_MAX_SPARE_SERVERS` | calculated | fixed values instead of the formula |

## Pool sizing

On every start the pool is sized from the container memory limit (`docker run -m` / compose `memory`; host RAM if unlimited):

```
pm.max_children      = (RAM - 64MB) / 64MB   (min 2, max 256)
pm.start_servers     = max_children / 4      (min 2)
pm.min_spare_servers = max_children / 8      (min 1)
pm.max_spare_servers = max_children / 2
```

| Memory | max_children | start | spare |
|---|---|---|---|
| 512 MB | 7 | 2 | 1–3 |
| 1 GB | 15 | 3 | 1–7 |
| 2 GB | 31 | 7 | 3–15 |

The result is logged: `[openpanel] PHP 8.5.12 | 1024MB | user root | listen 9000 | max_children=15 start=3 spare=1-7`.

<details>
<summary>Details</summary>

- Only memory counts, not CPU. A `USR2` reload keeps the calculated values.
- `memory_limit` comes from your php.ini. If many workers hit a large limit at once, the kernel kills a worker, not the container. Raise `PHPFPM_WORKER_MB` for a more conservative pool.
- Pool configs in `/usr/local/etc/php-fpm.d/` are read alphabetically, later wins: the official `www.conf` / `docker.conf` / `zz-docker.conf`, then `zz-openpanel.conf` (image defaults: listen 9000, `clear_env = no`, stderr logs, `/ping`, `pm.max_requests = 500`, `pm.process_idle_timeout = 10s`), then `zz-runtime.conf` (written at start: user, listen, pool size).

</details>

## Webservers

The webserver needs the same files at the same path (`/var/www/html`), e.g. the same volume in both containers.

<details open>
<summary><b>nginx</b></summary>

```nginx
location ~ \.php$ {
    include fastcgi_params;
    fastcgi_param SCRIPT_FILENAME $document_root$fastcgi_script_name;
    fastcgi_pass php:9000;
}
```

</details>

<details>
<summary><b>Apache</b> (mod_proxy_fcgi)</summary>

```apache
<FilesMatch "\.php$">
    SetHandler "proxy:fcgi://php:9000"
</FilesMatch>
```

</details>

<details>
<summary><b>Caddy</b></summary>

```caddy
example.com {
    root * /var/www/html
    php_fastcgi php:9000
    file_server
}
```

</details>

## Security patches for EOL PHP

PHP 5.6 – 8.2 get no more releases from php.net, and the official images for them sit on archived Debian releases or stop being rebuilt. Our EOL tags are built differently (same idea as CloudLinux alt-php or Debian/Ubuntu ESM):

| Step | What |
|---|---|
| Base | `debian:trixie-slim`, so OpenSSL, libxml2, curl, ICU... get Debian security updates every night |
| Source | last php.net release, sha256-checked ([`sources.txt`](build/src/sources.txt)) |
| Backports | patch stack from [shivammathur/php-builder](https://github.com/shivammathur/php-builder) (follows [Sury](https://deb.sury.org)), pinned in [`php-builder.ref`](build/src/php-builder.ref) |
| Layout | Debian packaging patches left out ([`skip-patches.txt`](build/src/skip-patches.txt), [`revert-patches.txt`](build/src/revert-patches.txt)), so it behaves like official `php:X.Y-fpm` |
| Own fixes | [`patches/<version>/`](patches/), applied last, each with a regression test |
| Flags | same configure options as the official images ([`build-php.sh`](build/src/build-php.sh)); patched source kept as `/usr/src/php.tar.xz` |

A build fails if any patch stops applying, and every image is tested on amd64 and arm64 before publishing.

**See what's applied** in an image (one line per patch, with the advisories it fixes):

```bash
docker run --rm --entrypoint cat openpanel/php-fpm:7.4 /usr/local/share/php-patches/7.4.txt
```

```
php-builder/0160-Avoid-state-corruption-via-bailout.patch	CVE-2026-109618 CVE-2026-109619 GHSA-6wmf-4rv5-p3rp GHSA-w8hw-w9fx-j79w
```

The same data is kept in [`status.json`](status.json) (`backports`), and the [OpenPanel vulnerability page](https://openpanel.com/security/vulnerabilities/) marks those CVEs as patched.

### Backported CVEs

Security fixes in the EOL images that php.net never released for those versions. *Shipped since* is the first nightly build that contained the fix. Updated by every build.

8.2 starts from 8.2.37 (17 December 2026), which already has every fix php.net published up to that day, so 8.2 is listed here only for newer advisories.

<!-- backports:start -->
<details>
<summary><b>84 advisories</b> backported to the EOL tags (click to expand)</summary>

| CVE | PHP advisory | Fixed in tags | Shipped since |
|---|---|---|---|
| [CVE-2026-151112](https://www.cve.org/CVERecord?id=CVE-2026-151112) | [GHSA-jh9v-8282-q3w8](https://github.com/php/php-src/security/advisories/GHSA-jh9v-8282-q3w8) | 7.4, 8.0 | 2026-12-21 |
| [CVE-2026-150739](https://www.cve.org/CVERecord?id=CVE-2026-150739) | [GHSA-2cjx-4p9f-p5vq](https://github.com/php/php-src/security/advisories/GHSA-2cjx-4p9f-p5vq) | 8.1 | 2026-12-21 |
| [CVE-2026-150630](https://www.cve.org/CVERecord?id=CVE-2026-150630) | [GHSA-q3c8-9r63-7m6r](https://github.com/php/php-src/security/advisories/GHSA-q3c8-9r63-7m6r) | 5.6 – 8.1 | 2026-12-21 |
| [CVE-2026-150387](https://www.cve.org/CVERecord?id=CVE-2026-150387) | [GHSA-q8fm-p8fx-h6r6](https://github.com/php/php-src/security/advisories/GHSA-q8fm-p8fx-h6r6) | 5.6 – 8.1 | 2026-12-21 |
| [CVE-2026-151113](https://www.cve.org/CVERecord?id=CVE-2026-151113) | [GHSA-6mvj-rw88-vq2q](https://github.com/php/php-src/security/advisories/GHSA-6mvj-rw88-vq2q) | 5.6 – 8.1 | 2026-12-17 |
| [CVE-2026-151083](https://www.cve.org/CVERecord?id=CVE-2026-151083) | [GHSA-588p-2r25-9crr](https://github.com/php/php-src/security/advisories/GHSA-588p-2r25-9crr) | 5.6 – 8.1 | 2026-12-17 |
| [CVE-2026-151070](https://www.cve.org/CVERecord?id=CVE-2026-151070) | [GHSA-2pc2-jj6q-5rph](https://github.com/php/php-src/security/advisories/GHSA-2pc2-jj6q-5rph) | 5.6 – 8.1 | 2026-12-17 |
| [CVE-2026-151056](https://www.cve.org/CVERecord?id=CVE-2026-151056) | [GHSA-2j6r-mvv5-p6pf](https://github.com/php/php-src/security/advisories/GHSA-2j6r-mvv5-p6pf) | 5.6 – 8.1 | 2026-12-17 |
| [CVE-2026-151055](https://www.cve.org/CVERecord?id=CVE-2026-151055) | [GHSA-m3cq-rxj5-32q9](https://github.com/php/php-src/security/advisories/GHSA-m3cq-rxj5-32q9) | 5.6 – 8.1 | 2026-12-17 |
| [CVE-2026-150728](https://www.cve.org/CVERecord?id=CVE-2026-150728) | [GHSA-8mvj-9vcm-2r68](https://github.com/php/php-src/security/advisories/GHSA-8mvj-9vcm-2r68) | 5.6 – 8.1 | 2026-12-17 |
| [CVE-2026-150185](https://www.cve.org/CVERecord?id=CVE-2026-150185) | [GHSA-m3cg-vcm6-v2vc](https://github.com/php/php-src/security/advisories/GHSA-m3cg-vcm6-v2vc) | 5.6 – 8.1 | 2026-12-17 |
| [CVE-2026-128988](https://www.cve.org/CVERecord?id=CVE-2026-128988) | [GHSA-8w5p-3fr7-83xp](https://github.com/php/php-src/security/advisories/GHSA-8w5p-3fr7-83xp) | 5.6 – 8.1 | 2026-12-17 |
| [CVE-2024-8928](https://www.cve.org/CVERecord?id=CVE-2024-8928) | [GHSA-626f-5vcj-8h2p](https://github.com/php/php-src/security/advisories/GHSA-626f-5vcj-8h2p) | 5.6 – 8.1 | 2026-12-17 |
| [CVE-2026-129538](https://www.cve.org/CVERecord?id=CVE-2026-129538) | [GHSA-5j3f-64r7-f564](https://github.com/php/php-src/security/advisories/GHSA-5j3f-64r7-f564) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2026-129506](https://www.cve.org/CVERecord?id=CVE-2026-129506) | [GHSA-4646-p932-gw34](https://github.com/php/php-src/security/advisories/GHSA-4646-p932-gw34) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2026-129496](https://www.cve.org/CVERecord?id=CVE-2026-129496) | [GHSA-gr4f-wgx5-jpfv](https://github.com/php/php-src/security/advisories/GHSA-gr4f-wgx5-jpfv) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2026-129292](https://www.cve.org/CVERecord?id=CVE-2026-129292) | [GHSA-3mg3-cr28-46gc](https://github.com/php/php-src/security/advisories/GHSA-3mg3-cr28-46gc) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2026-129291](https://www.cve.org/CVERecord?id=CVE-2026-129291) | [GHSA-jm4m-qfqx-967m](https://github.com/php/php-src/security/advisories/GHSA-jm4m-qfqx-967m) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2026-129289](https://www.cve.org/CVERecord?id=CVE-2026-129289) | [GHSA-qc49-hpvq-g2w6](https://github.com/php/php-src/security/advisories/GHSA-qc49-hpvq-g2w6) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2026-128090](https://www.cve.org/CVERecord?id=CVE-2026-128090) | [GHSA-68fq-fh7h-f8gr](https://github.com/php/php-src/security/advisories/GHSA-68fq-fh7h-f8gr) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2026-128064](https://www.cve.org/CVERecord?id=CVE-2026-128064) | [GHSA-f6gg-rchx-xw8j](https://github.com/php/php-src/security/advisories/GHSA-f6gg-rchx-xw8j) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2026-127960](https://www.cve.org/CVERecord?id=CVE-2026-127960) | [GHSA-mmf9-xm3v-hg2x](https://github.com/php/php-src/security/advisories/GHSA-mmf9-xm3v-hg2x) | 7.0 – 8.1 | 2026-12-11 |
| [CVE-2026-126714](https://www.cve.org/CVERecord?id=CVE-2026-126714) | [GHSA-fm2m-fjf5-v3cp](https://github.com/php/php-src/security/advisories/GHSA-fm2m-fjf5-v3cp) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2026-115560](https://www.cve.org/CVERecord?id=CVE-2026-115560) | [GHSA-658j-r8rw-q6mx](https://github.com/php/php-src/security/advisories/GHSA-658j-r8rw-q6mx) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2026-109619](https://www.cve.org/CVERecord?id=CVE-2026-109619) | [GHSA-6wmf-4rv5-p3rp](https://github.com/php/php-src/security/advisories/GHSA-6wmf-4rv5-p3rp) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2026-109618](https://www.cve.org/CVERecord?id=CVE-2026-109618) | [GHSA-w8hw-w9fx-j79w](https://github.com/php/php-src/security/advisories/GHSA-w8hw-w9fx-j79w) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2026-92842](https://www.cve.org/CVERecord?id=CVE-2026-92842) | [GHSA-88hq-2827-7pg6](https://github.com/php/php-src/security/advisories/GHSA-88hq-2827-7pg6) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2026-91769](https://www.cve.org/CVERecord?id=CVE-2026-91769) | [GHSA-vvx9-73fr-5jjx](https://github.com/php/php-src/security/advisories/GHSA-vvx9-73fr-5jjx) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2026-91768](https://www.cve.org/CVERecord?id=CVE-2026-91768) | [GHSA-62xp-839h-2637](https://github.com/php/php-src/security/advisories/GHSA-62xp-839h-2637) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2026-91767](https://www.cve.org/CVERecord?id=CVE-2026-91767) | [GHSA-xr7j-rvgx-xq5p](https://github.com/php/php-src/security/advisories/GHSA-xr7j-rvgx-xq5p) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2026-91766](https://www.cve.org/CVERecord?id=CVE-2026-91766) | [GHSA-fpwc-w8rq-cr92](https://github.com/php/php-src/security/advisories/GHSA-fpwc-w8rq-cr92) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2026-91765](https://www.cve.org/CVERecord?id=CVE-2026-91765) | [GHSA-rgrp-mwpx-f6rm](https://github.com/php/php-src/security/advisories/GHSA-rgrp-mwpx-f6rm) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2026-17545](https://www.cve.org/CVERecord?id=CVE-2026-17545) | [GHSA-9f67-6fw4-hpfp](https://github.com/php/php-src/security/advisories/GHSA-9f67-6fw4-hpfp) | 7.2 – 8.1 | 2026-12-11 |
| [CVE-2026-17543](https://www.cve.org/CVERecord?id=CVE-2026-17543) | [GHSA-7qpv-r5mr-78m4](https://github.com/php/php-src/security/advisories/GHSA-7qpv-r5mr-78m4) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2026-15353](https://www.cve.org/CVERecord?id=CVE-2026-15353) | [GHSA-q23r-hr55-xmpg](https://github.com/php/php-src/security/advisories/GHSA-q23r-hr55-xmpg) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2026-9672](https://www.cve.org/CVERecord?id=CVE-2026-9672) | - | 7.2 – 8.1 | 2026-12-11 |
| [CVE-2026-7568](https://www.cve.org/CVERecord?id=CVE-2026-7568) | [GHSA-96wq-48vp-hh57](https://github.com/php/php-src/security/advisories/GHSA-96wq-48vp-hh57) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2026-7262](https://www.cve.org/CVERecord?id=CVE-2026-7262) | [GHSA-hmxp-6pc4-f3vv](https://github.com/php/php-src/security/advisories/GHSA-hmxp-6pc4-f3vv) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2026-7261](https://www.cve.org/CVERecord?id=CVE-2026-7261) | [GHSA-m33r-qmcv-p97q](https://github.com/php/php-src/security/advisories/GHSA-m33r-qmcv-p97q) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2026-7259](https://www.cve.org/CVERecord?id=CVE-2026-7259) | [GHSA-wm6j-2649-pv75](https://github.com/php/php-src/security/advisories/GHSA-wm6j-2649-pv75) | 8.0, 8.1 | 2026-12-11 |
| [CVE-2026-7258](https://www.cve.org/CVERecord?id=CVE-2026-7258) | [GHSA-m8rr-4c36-8gq4](https://github.com/php/php-src/security/advisories/GHSA-m8rr-4c36-8gq4) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2026-6735](https://www.cve.org/CVERecord?id=CVE-2026-6735) | [GHSA-7qg2-v9fj-4mwv](https://github.com/php/php-src/security/advisories/GHSA-7qg2-v9fj-4mwv) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2026-6722](https://www.cve.org/CVERecord?id=CVE-2026-6722) | [GHSA-85c2-q967-79q5](https://github.com/php/php-src/security/advisories/GHSA-85c2-q967-79q5) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2026-6103](https://www.cve.org/CVERecord?id=CVE-2026-6103) | [GHSA-j3wh-g957-2m85](https://github.com/php/php-src/security/advisories/GHSA-j3wh-g957-2m85) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2025-14181](https://www.cve.org/CVERecord?id=CVE-2025-14181) | [GHSA-cj93-vc83-wgqv](https://github.com/php/php-src/security/advisories/GHSA-cj93-vc83-wgqv) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2025-14179](https://www.cve.org/CVERecord?id=CVE-2025-14179) | [GHSA-w476-322c-wpvm](https://github.com/php/php-src/security/advisories/GHSA-w476-322c-wpvm) | 8.0, 8.1 | 2026-12-11 |
| [CVE-2025-14178](https://www.cve.org/CVERecord?id=CVE-2025-14178) | [GHSA-h96m-rvf9-jgm2](https://github.com/php/php-src/security/advisories/GHSA-h96m-rvf9-jgm2) | 7.2 – 8.0 | 2026-12-11 |
| [CVE-2025-14177](https://www.cve.org/CVERecord?id=CVE-2025-14177) | [GHSA-3237-qqm7-mfv7](https://github.com/php/php-src/security/advisories/GHSA-3237-qqm7-mfv7) | 7.3 – 8.0 | 2026-12-11 |
| [CVE-2025-6491](https://www.cve.org/CVERecord?id=CVE-2025-6491) | [GHSA-453j-q27h-5p8x](https://github.com/php/php-src/security/advisories/GHSA-453j-q27h-5p8x) | 5.6 – 8.0 | 2026-12-11 |
| [CVE-2025-1861](https://www.cve.org/CVERecord?id=CVE-2025-1861) | [GHSA-52jp-hrpf-2jff](https://github.com/php/php-src/security/advisories/GHSA-52jp-hrpf-2jff) | 7.0 – 8.0 | 2026-12-11 |
| [CVE-2025-1736](https://www.cve.org/CVERecord?id=CVE-2025-1736) | [GHSA-hgf5-96fm-v528](https://github.com/php/php-src/security/advisories/GHSA-hgf5-96fm-v528) | 5.6 – 8.0 | 2026-12-11 |
| [CVE-2025-1735](https://www.cve.org/CVERecord?id=CVE-2025-1735) | [GHSA-hrwm-9436-5mv3](https://github.com/php/php-src/security/advisories/GHSA-hrwm-9436-5mv3) | 5.6 – 8.0 | 2026-12-11 |
| [CVE-2025-1734](https://www.cve.org/CVERecord?id=CVE-2025-1734) | [GHSA-pcmh-g36c-qc44](https://github.com/php/php-src/security/advisories/GHSA-pcmh-g36c-qc44) | 7.0 – 8.0 | 2026-12-11 |
| [CVE-2025-1220](https://www.cve.org/CVERecord?id=CVE-2025-1220) | [GHSA-3cr5-j632-f35r](https://github.com/php/php-src/security/advisories/GHSA-3cr5-j632-f35r) | 5.6 – 8.0 | 2026-12-11 |
| [CVE-2025-1219](https://www.cve.org/CVERecord?id=CVE-2025-1219) | [GHSA-p3x9-6h7p-cgfc](https://github.com/php/php-src/security/advisories/GHSA-p3x9-6h7p-cgfc) | 7.4, 8.0 | 2026-12-11 |
| [CVE-2025-1218](https://www.cve.org/CVERecord?id=CVE-2025-1218) | [GHSA-r6x9-5r99-36j7](https://github.com/php/php-src/security/advisories/GHSA-r6x9-5r99-36j7) | 5.6 – 8.1 | 2026-12-11 |
| [CVE-2025-1217](https://www.cve.org/CVERecord?id=CVE-2025-1217) | [GHSA-v8xr-gpvj-cx9g](https://github.com/php/php-src/security/advisories/GHSA-v8xr-gpvj-cx9g) | 7.0 – 8.0 | 2026-12-11 |
| [CVE-2024-11236](https://www.cve.org/CVERecord?id=CVE-2024-11236) | [GHSA-5hqh-c84r-qjcv](https://github.com/php/php-src/security/advisories/GHSA-5hqh-c84r-qjcv) | 5.6 – 8.0 | 2026-12-11 |
| [CVE-2024-11234](https://www.cve.org/CVERecord?id=CVE-2024-11234) | [GHSA-c5f2-jwm7-mmq2](https://github.com/php/php-src/security/advisories/GHSA-c5f2-jwm7-mmq2) | 5.6 – 8.0 | 2026-12-11 |
| [CVE-2024-11233](https://www.cve.org/CVERecord?id=CVE-2024-11233) | [GHSA-r977-prxv-hc43](https://github.com/php/php-src/security/advisories/GHSA-r977-prxv-hc43) | 5.6 – 8.0 | 2026-12-11 |
| [CVE-2024-9026](https://www.cve.org/CVERecord?id=CVE-2024-9026) | [GHSA-865w-9rf3-2wh5](https://github.com/php/php-src/security/advisories/GHSA-865w-9rf3-2wh5) | 7.4, 8.0 | 2026-12-11 |
| [CVE-2024-8932](https://www.cve.org/CVERecord?id=CVE-2024-8932) | [GHSA-g665-fm4p-vhff](https://github.com/php/php-src/security/advisories/GHSA-g665-fm4p-vhff) | 5.6 – 8.0 | 2026-12-11 |
| [CVE-2024-8929](https://www.cve.org/CVERecord?id=CVE-2024-8929) | [GHSA-h35g-vwh6-m678](https://github.com/php/php-src/security/advisories/GHSA-h35g-vwh6-m678) | 5.6 – 8.0 | 2026-12-11 |
| [CVE-2024-8927](https://www.cve.org/CVERecord?id=CVE-2024-8927) | [GHSA-94p6-54jq-9mwp](https://github.com/php/php-src/security/advisories/GHSA-94p6-54jq-9mwp) | 5.6 – 8.0 | 2026-12-11 |
| [CVE-2024-8926](https://www.cve.org/CVERecord?id=CVE-2024-8926) | [GHSA-p99j-rfp4-xqvq](https://github.com/php/php-src/security/advisories/GHSA-p99j-rfp4-xqvq) | 5.6 – 8.0 | 2026-12-11 |
| [CVE-2024-8925](https://www.cve.org/CVERecord?id=CVE-2024-8925) | [GHSA-9pqp-7h25-4f32](https://github.com/php/php-src/security/advisories/GHSA-9pqp-7h25-4f32) | 5.6 – 8.0 | 2026-12-11 |
| [CVE-2024-5585](https://www.cve.org/CVERecord?id=CVE-2024-5585) | [GHSA-9fcc-425m-g385](https://github.com/php/php-src/security/advisories/GHSA-9fcc-425m-g385) | 7.4, 8.0 | 2026-12-11 |
| [CVE-2024-5458](https://www.cve.org/CVERecord?id=CVE-2024-5458) | [GHSA-w8qr-v226-r27w](https://github.com/php/php-src/security/advisories/GHSA-w8qr-v226-r27w) | 5.6 – 8.0 | 2026-12-11 |
| [CVE-2024-4577](https://www.cve.org/CVERecord?id=CVE-2024-4577) | [GHSA-3qgc-jrrr-25jv](https://github.com/php/php-src/security/advisories/GHSA-3qgc-jrrr-25jv) | 5.6 – 8.0 | 2026-12-11 |
| [CVE-2024-2756](https://www.cve.org/CVERecord?id=CVE-2024-2756) | [GHSA-wpj3-hf5j-x4v4](https://github.com/php/php-src/security/advisories/GHSA-wpj3-hf5j-x4v4) | 5.6 – 8.0 | 2026-12-11 |
| [CVE-2024-1874](https://www.cve.org/CVERecord?id=CVE-2024-1874) | - | 7.4, 8.0 | 2026-12-11 |
| [CVE-2023-3824](https://www.cve.org/CVERecord?id=CVE-2023-3824) | [GHSA-jqcx-ccgc-xwhv](https://github.com/php/php-src/security/advisories/GHSA-jqcx-ccgc-xwhv) | 5.6 – 7.4 | 2026-12-11 |
| [CVE-2023-3823](https://www.cve.org/CVERecord?id=CVE-2023-3823) | [GHSA-3qrf-m4j2-pcrr](https://github.com/php/php-src/security/advisories/GHSA-3qrf-m4j2-pcrr) | 5.6 – 7.4 | 2026-12-11 |
| [CVE-2023-3247](https://www.cve.org/CVERecord?id=CVE-2023-3247) | [GHSA-76gg-c692-v2mw](https://github.com/php/php-src/security/advisories/GHSA-76gg-c692-v2mw) | 5.6 | 2026-12-11 |
| [CVE-2023-0662](https://www.cve.org/CVERecord?id=CVE-2023-0662) | [GHSA-54hq-v5wp-fqgv](https://github.com/php/php-src/security/advisories/GHSA-54hq-v5wp-fqgv) | 5.6 – 7.4 | 2026-12-11 |
| [CVE-2022-31629](https://www.cve.org/CVERecord?id=CVE-2022-31629) | - | 5.6 – 8.0 | 2026-12-11 |
| [CVE-2019-18218](https://www.cve.org/CVERecord?id=CVE-2019-18218) | - | 7.1 | 2026-12-11 |
| [CVE-2019-13224](https://www.cve.org/CVERecord?id=CVE-2019-13224) | - | 5.6, 7.0 | 2026-12-11 |
| [CVE-2019-11043](https://www.cve.org/CVERecord?id=CVE-2019-11043) | - | 5.6 – 8.1 | 2026-12-11 |
| - | [GHSA-www2-q4fc-65wf](https://github.com/php/php-src/security/advisories/GHSA-www2-q4fc-65wf) | 5.6 – 8.0 | 2026-12-11 |
| - | [GHSA-wg4p-4hqh-c3g9](https://github.com/php/php-src/security/advisories/GHSA-wg4p-4hqh-c3g9) | 7.0 – 8.0 | 2026-12-11 |
| - | [GHSA-q6x7-frmf-grcw](https://github.com/php/php-src/security/advisories/GHSA-q6x7-frmf-grcw) | 5.6 – 8.0 | 2026-12-11 |
| - | [GHSA-ch8v-r6jh-4vvr](https://github.com/php/php-src/security/advisories/GHSA-ch8v-r6jh-4vvr) | 5.6 – 8.1 | 2026-12-11 |
| - | [GHSA-4w77-75f9-2c8w](https://github.com/php/php-src/security/advisories/GHSA-4w77-75f9-2c8w) | 5.6 – 8.0 | 2026-12-11 |

</details>
<!-- backports:end -->

> [!WARNING]
> Backports are best effort: some fixes are partial on old branches, and bundled libraries in old PHP (e.g. PCRE in 5.6 – 7.2) are older than Debian's. Keep EOL sites isolated and upgrade when you can.

## FAQ

<details>
<summary><b>How do I run PHP 5.6 or 7.x in Docker today?</b></summary>

Use `openpanel/php-fpm:5.6`, `:7.0` … `:7.4`, `:8.0`, `:8.1` or `:8.2`. They're built from source on Debian 13 with [security backports](#security-patches-for-eol-php) and rebuilt nightly.
</details>

<details>
<summary><b>How is this different from the official <code>php:fpm</code> image?</b></summary>

It starts from the official image (EOL versions: same layout, built from source) and adds common extensions, Composer, memory-based pool tuning, unix socket mode, `phpaddmod`/`phpdelmod`, no compiler toolchain, nightly rebuilds and a published Trivy scan.
</details>

<details>
<summary><b>Why is there no <code>latest</code> tag?</b></summary>

A PHP minor upgrade can break apps. Pin e.g. `:8.4`; you still get every 8.4.x patch automatically.
</details>

<details>
<summary><b>Why root by default? How do I run as non-root?</b></summary>

With rootless Podman/Docker, root in the container is already your unprivileged host user, and it avoids permission issues on bind mounts. For a non-root pool set `APP_USER=www-data` (optionally `APP_GROUP`).
</details>

<details>
<summary><b>How do I use a unix socket?</b></summary>

`PHPFPM_LISTEN=socket` (→ `/run/php/php-fpm-X.Y/www.sock`) or `PHPFPM_LISTEN=/path/to.sock`, and share the directory with the webserver container.

Every start listens on its own `www.sock.<id>` and `www.sock` is a link to it, set only once php-fpm accepts connections. A second container with the same directory takes over without a failed request, then the first can be stopped: it finishes running requests for up to `PHPFPM_STOP_TIMEOUT` seconds (use at least that for `docker stop -t`). Images with this have the label `com.openpanel.php.handover=1`.
</details>

<details>
<summary><b>WordPress, Laravel, Composer, ionCube?</b></summary>

Yes. Mount the project at `/var/www/html`; required extensions are included; use `docker exec php composer install` or WP-CLI. For ionCube see [Configuration](#configuration) (there is no ionCube loader for PHP 8.0).
</details>

<details>
<summary><b>ARM64 (Apple Silicon, Graviton, Raspberry Pi)?</b></summary>

Yes, every tag is a multi-arch manifest, built and tested natively on both architectures.
</details>

## Building

- **CI** ([`build.yml`](.github/workflows/build.yml)): nightly at 02:00 UTC, on push to `main`, or manually (*Actions → Build and publish → Run workflow*, optionally e.g. `8.4 8.5`). Builds natively on amd64 + arm64, tests with [`test.sh`](test.sh), publishes, scans, and updates the [tag table](#tags). Branches other than `main` only build and test.
- **Locally**: `./build.sh 8.4` (docker or podman), `./build.sh all`, `PUSH=1 ./build.sh 8.4` for a multi-arch push. Test: `./test.sh openpanel/php-fpm:8.4`.
- **Upstream watch** ([`watch.yml`](.github/workflows/watch.yml)): daily at 01:00 UTC, opens a PR when a source-built version gets a php.net release or new [php-builder](https://github.com/shivammathur/php-builder) backports (built and tested on its branch), and an issue for php.net security releases, new PHP versions and versions reaching EOL within 30 days.
- **Versions**: [`versions.txt`](versions.txt): `php:<tag>` for supported versions, `src:trixie` for EOL versions built from source ([`build/src/`](build/src/)).

Issues and pull requests are welcome.

## License

[MIT](LICENSE) - Stefan Pejcic <stefan@pejcic.rs> - https://github.com/stefanpejcic/php-fpm
