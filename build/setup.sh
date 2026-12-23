#!/bin/sh
# Build-time setup for openpanel/php-fpm. Runs once inside `docker build`, never at container start.
set -eu

PHP_MM="$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')"
PHP_ID="$(php -r 'echo PHP_VERSION_ID;')"
. /etc/os-release
CODENAME="${VERSION_CODENAME:-$(sed -n 's/^VERSION=.*(\(.*\)).*/\1/p' /etc/os-release)}"
echo "==> PHP ${PHP_MM} (${PHP_ID}) on Debian ${CODENAME} ($(uname -m))"

export DEBIAN_FRONTEND=noninteractive

# ---------------------------------------------------------------------------
# 1. EOL Debian releases (stretch, buster, bullseye) live on archive.debian.org.
#    Rewritten here once so apt (and phpaddmod at runtime) keeps working.
# ---------------------------------------------------------------------------
use_archive() {
    echo "==> switching apt to archive.debian.org for ${CODENAME}"
    rm -f /etc/apt/sources.list.d/*.list /etc/apt/sources.list.d/*.sources
    case "$CODENAME" in
        stretch|buster) sec="deb http://archive.debian.org/debian-security ${CODENAME}/updates main" ;;
        *)              sec="deb http://archive.debian.org/debian-security ${CODENAME}-security main" ;;
    esac
    printf 'deb http://archive.debian.org/debian %s main\n%s\n' "$CODENAME" "$sec" > /etc/apt/sources.list
    printf 'Acquire::Check-Valid-Until "false";\nAcquire::AllowInsecureRepositories "true";\nAPT::Get::AllowUnauthenticated "true";\n' \
        > /etc/apt/apt.conf.d/99openpanel-archive
}
# archive.debian.org and deb.debian.org time out now and then, retry instead of failing the build (also used by phpaddmod later)
printf 'Acquire::Retries "5";\nAcquire::http::Timeout "30";\nAcquire::https::Timeout "30";\n' > /etc/apt/apt.conf.d/80openpanel-retries
case "$CODENAME" in
    jessie|stretch|buster|bullseye) use_archive ;;
esac
apt_update() { for i in 1 2 3; do apt-get update -q && return 0; sleep $((i * 15)); done; return 1; }
if ! apt_update; then
    use_archive
    apt_update
fi

# ---------------------------------------------------------------------------
# 2. Tools OpenPanel runs inside the container (ps for install status, less for wp-cli, unzip for composer/wp)
# ---------------------------------------------------------------------------
# security updates the official base image doesn't have yet (or never gets again, e.g. php:8.1 after PHP 8.1 EOL);
# archived Debian releases get no more updates, nothing to upgrade there
case "$CODENAME" in
    jessie|stretch|buster|bullseye) ;;
    *) for i in 1 2 3; do apt-get upgrade -y -q && break; [ "$i" = 3 ] && exit 1; sleep $((i * 15)); apt_update || true; done ;;
esac

for i in 1 2 3; do
    apt-get install -y -q --no-install-recommends procps less unzip ca-certificates curl xz-utils && break
    [ "$i" = 3 ] && exit 1; sleep $((i * 15)); apt_update || true
done

# ---------------------------------------------------------------------------
# 3. Extensions included by default
# ---------------------------------------------------------------------------
# PHP built from source (build/src/build-php.sh): compiler flags old PHP needs with the current gcc/ICU/OpenSSL
[ -f /usr/local/etc/php-build.env ] && . /usr/local/etc/php-build.env
# AVIF needs libaom/libavif built from source on old Debian releases, skip it there
case "$CODENAME" in jessie|stretch|buster|bullseye) export IPE_GD_WITHOUTAVIF=1 ;; esac

loaded() {
    m="$1"
    case "$m" in opcache) m="zend opcache" ;; sodium) m="sodium|libsodium" ;; esac   # PHP 5.6 calls it libsodium
    php -m 2>/dev/null | tr '[:upper:]' '[:lower:]' | grep -qxE "$m"
}

REQUIRED="bcmath calendar exif ftp gd gettext intl mysqli opcache pcntl pdo_mysql pdo_pgsql pgsql tidy zip uuid"
# pecl extensions: required too, only a pre-release PHP (RC) may ship without the ones that don't support it yet
OPTIONAL="igbinary msgpack apcu yaml redis"
# PHP minors that are GA but some PECL extensions haven't released support yet: built like a pre-release (missing ones skipped),
# remove a version from here once all of OPTIONAL build for it, so a missing extension fails the build again
PECL_PENDING="8.6"
PRERELEASE=0; case "$(php -r 'echo PHP_VERSION;')" in *RC*|*alpha*|*beta*|*dev*) PRERELEASE=1 ;; esac
case " $PECL_PENDING " in *" $PHP_MM "*) PRERELEASE=1 ;; esac

# pecl.php.net and the apt mirrors time out now and then, retry each install
ipe() { for i in 1 2 3; do install-php-extensions "$@" && return 0; echo "!!! install-php-extensions $* failed (attempt $i)"; sleep $((i * 20)); done; return 1; }
# redis 6.4.0 added a phpser prompt, install-php-extensions 2.13.4 answers it only if PECL's stable.txt says 6.4.0, but that
# still says 6.3.0 at times while pecl installs 6.4.0: phpser gets enabled and configure fails. With an explicit version it is
# always answered. Remove once https://github.com/mlocati/docker-php-extension-installer/issues/1414 is fixed.
# PHP < 7.4: the installer picks an older redis itself
pkg() {
    # fixed for PHP 8.6 upstream, but not released on PECL yet: build that commit. Remove each once its release is out
    # (igbinary > 3.2.17RC1, msgpack > 3.0.1, yaml > 2.3.0)
    case "$PHP_MM:$1" in
        8.6:igbinary) echo igbinary/igbinary@938c05d3eb953663b20f4bcc7ca5b4cafb249b52; return ;;
        8.6:msgpack)  echo msgpack/msgpack-php@4a6890850a9065f9a211951df4fc39c5a4c498ab; return ;;
        8.6:yaml)     echo php/pecl-file_formats-yaml@a77fb491dd4614290db8e56e87bd3b03b3e8fd01; return ;;
    esac
    if [ "$1" = redis ] && [ "$PHP_ID" -ge 70400 ]; then echo redis-6.4.0; else echo "$1"; fi
}
loaded sodium || REQUIRED="$REQUIRED sodium"

# the official PHP 8.6+ images have no pear/pecl, install-php-extensions gets it from pear.php.net, which at times answers
# 200 with an empty file (17 December 2026). Same installer from PEAR's own GitHub repo, by commit and sha256;
# if this fails too, install-php-extensions still tries pear.php.net
if ! command -v pecl >/dev/null 2>&1; then
    phar=/tmp/install-pear-nozlib.phar
    if curl -fsSL --retry 3 -o "$phar" https://raw.githubusercontent.com/pear/pearweb_phars/72aa5f771f56aaf826641b21159453f993e44450/install-pear-nozlib.phar \
        && echo "a71349da29f1a6e3f0792695b167e582375a93c70c0e9d35e7c4675697c5f039 *$phar" | sha256sum -c -; then
        prefix="$(php-config --prefix)"
        php -n -dshort_open_tag=0 -dopen_basedir= -derror_reporting=1803 -dmemory_limit=-1 "$phar" -d "$prefix/lib/php" -b "$prefix/bin" \
            || echo "!!! PEAR from GitHub could not be installed"
    fi
    rm -f "$phar"
fi

todo=""
for e in $REQUIRED; do loaded "$e" || todo="$todo $e"; done
opt=""
optpkg=""
for e in $OPTIONAL; do loaded "$e" || { opt="$opt $e"; optpkg="$optpkg $(pkg "$e")"; }; done

# one install-php-extensions run is much faster (build deps installed/removed once)
# shellcheck disable=SC2086
if [ "$PRERELEASE" = 1 ]; then
    # pre-release or PECL_PENDING PHP: PECL extensions that don't support it yet fail, one try each and skip them
    [ -n "$todo" ] && ipe $todo
    for e in $opt; do
        install-php-extensions "$(pkg "$e")" || echo "!!! WARNING: $e doesn't build on PHP ${PHP_MM} yet, skipping"
    done
elif ! install-php-extensions $todo $optpkg; then
    echo "!!! combined install failed, retrying one by one"
    [ -n "$todo" ] && ipe $todo
    for e in $opt; do
        loaded "$e" && continue
        ipe "$(pkg "$e")" || { echo "!!! $e could not be installed for PHP ${PHP_MM}" >&2; exit 1; }
    done
fi

# ---------------------------------------------------------------------------
# 4. PHP-FPM config (version aware - older fpm rejects unknown directives)
# ---------------------------------------------------------------------------
# no per-request access log, the webserver already logs requests
sed -i '/^access\.log/d' /usr/local/etc/php-fpm.d/docker.conf

conf=/usr/local/etc/php-fpm.d/zz-openpanel.conf
{
    echo "; openpanel/php-fpm defaults - pool user and pm.* sizing are written at start to zz-runtime.conf"
    echo "[global]"
    echo "daemonize = no"
    echo "error_log = /proc/self/fd/2"
    echo "log_level = notice"
    echo "pid = /run/php-fpm.pid"
    echo
    echo "[www]"
    echo "listen = 9000"
    echo "clear_env = no"
    echo "catch_workers_output = yes"
    [ "$PHP_ID" -ge 70300 ] && echo "decorate_workers_output = no"
    echo "ping.path = /ping"
    echo "ping.response = pong"
    echo "pm.status_path = /status/php-fpm"
    echo "pm = dynamic"
    echo "pm.max_requests = 500"
    echo "pm.process_idle_timeout = 10s"
} > "$conf"

echo "fastcgi.logging = Off" > /usr/local/etc/php/conf.d/docker-fpm.ini

# ---------------------------------------------------------------------------
# 5. Cleanup (keep /usr/src/php.tar.xz and /usr/local/include/php - install-php-extensions needs it for bundled extensions)
# ---------------------------------------------------------------------------
docker-php-source delete 2>/dev/null || true
# The official Debian images keep gcc/g++/perl (~250MB) and install-php-extensions marks every package as manual.
# Keep only what PHP and its extensions link against (same trick the official php Dockerfile uses) plus a few tools,
# everything else goes. phpaddmod reinstalls the compiler when an extension has to be built.
apt-mark auto '.*' > /dev/null
for p in apt adduser ca-certificates curl xz-utils procps less unzip tzdata debian-archive-keyring openssl; do apt-mark manual "$p" > /dev/null 2>&1 || true; done
find /usr/local -type f \( -perm -u+x -o -name '*.so' \) -exec ldd '{}' ';' 2>/dev/null \
    | awk '/=>/ { so = $(NF-1); if (index(so, "/usr/local/") == 1) next; gsub("^/(usr/)?", "", so); printf "*%s\n", so }' \
    | sort -u | xargs -r dpkg-query --search 2>/dev/null | grep -v "^diversion" | cut -d: -f1 | tr -d " " | tr "," "\n" | sort -u | xargs -r apt-mark manual > /dev/null
apt-get purge -y -q --auto-remove -o APT::AutoRemove::RecommendsImportant=false
apt-get clean
rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/* /root/.cache /root/.pearrc /usr/local/lib/php/.registry/.channel.*/*.tmp \
       /usr/local/lib/php/doc /usr/local/lib/php/test /usr/share/doc/* /usr/share/man/* /usr/share/info/*
mkdir -p /.composer /var/www/html
chmod 1777 /.composer

# ---------------------------------------------------------------------------
# 6. Sanity checks - the build fails here if something is broken
# ---------------------------------------------------------------------------
php -v
php -m
for e in $REQUIRED; do
    loaded "$e" || { echo "!!! $e is missing" >&2; exit 1; }
done
if [ "$PRERELEASE" = 0 ]; then
    for e in $OPTIONAL; do loaded "$e" || { echo "!!! $e is missing" >&2; exit 1; }; done
fi
php-fpm -t -R
composer --version --no-interaction 2>/dev/null | head -1
echo "==> done: PHP ${PHP_MM}"
