#!/bin/bash
# Builds an EOL PHP version from source on a current Debian release, with security backports applied.
# Produces the same layout as the official php:<ver>-fpm images (/usr/local, /usr/src/php.tar.xz, docker-php-*),
# so build/setup.sh, install-php-extensions and phpaddmod work unchanged.
#
#   upstream php-<release>.tar.xz (sha256 from sources.txt)
#   + php-builder config/patches/<minor>/series at the commit in php-builder.ref, minus skip-patches.txt
#   + our own patches/<minor>/*.patch (applied last, in name order)
#
# The patched tree is repacked as /usr/src/php.tar.xz, so bundled extensions built later (gd, intl, zip, soap...)
# get the same fixes. The list of applied patches is kept in /usr/local/share/php-patches/<minor>.txt, one per
# line: the patch, a tab, and the advisories (GHSA/CVE) it fixes.
set -euo pipefail

SRC=/tmp/src
MM="${PHP_VERSION:?PHP_VERSION (minor, e.g. 7.4) is required}"
read -r _ RELEASE SHA256 < <(awk -v v="$MM" '$1==v' "$SRC/sources.txt")
[ -n "${RELEASE:-}" ] || { echo "!!! $MM is not in build/src/sources.txt" >&2; exit 1; }
REF="$(grep -v '^#' "$SRC/php-builder.ref" | head -1 | tr -d '[:space:]')"
ID="$(echo "$RELEASE" | awk -F. '{printf "%d%02d%02d", $1, $2, $3}')"
echo "==> PHP $RELEASE from source, php-builder $REF"

export DEBIAN_FRONTEND=noninteractive
printf 'Acquire::Retries "5";\nAcquire::http::Timeout "30";\nAcquire::https::Timeout "30";\n' > /etc/apt/apt.conf.d/80openpanel-retries
# never pull in Debian's own PHP packages (same pin as the official images)
printf 'Package: php*\nPin: release *\nPin-Priority: -1\n' > /etc/apt/preferences.d/no-debian-php

deps="$PHPIZE_DEPS libtool automake ca-certificates curl xz-utils patch bison
      libargon2-dev libcurl4-openssl-dev libedit-dev libreadline-dev libonig-dev libsodium-dev
      libsqlite3-dev libssl-dev libxml2-dev zlib1g-dev"
for i in 1 2 3; do
    apt-get update -q && apt-get install -y -q --no-install-recommends $deps && break
    [ "$i" = 3 ] && exit 1; sleep $((i * 15))
done

# ---------------------------------------------------------------------------
# 1. source + patches
# ---------------------------------------------------------------------------
mkdir -p /usr/src && cd /usr/src
dl() { for i in 1 2 3; do curl -fsSL --retry 3 -o "$2" "$1" && return 0; sleep $((i * 10)); done; return 1; }
dl "https://www.php.net/distributions/php-$RELEASE.tar.xz" php.tar.xz \
    || dl "https://museum.php.net/php${MM%%.*}/php-$RELEASE.tar.xz" php.tar.xz
echo "$SHA256 *php.tar.xz" | sha256sum -c -
mkdir -p php && tar -Jxf php.tar.xz -C php --strip-components=1 && rm php.tar.xz

mkdir -p /tmp/php-builder
dl "https://codeload.github.com/shivammathur/php-builder/tar.gz/$REF" /tmp/php-builder.tar.gz
tar -xzf /tmp/php-builder.tar.gz -C /tmp/php-builder --strip-components=3 "php-builder-$REF/config/patches/$MM"
PB=/tmp/php-builder/$MM

skip_re="$(grep -vE '^\s*(#|$)' "$SRC/skip-patches.txt" | while read -r a b; do
    case "$a" in from:*) if [ "$ID" -ge "${a#from:}" ]; then echo "$b"; fi ;; *) echo "$a" ;; esac
done | paste -sd'|')"
revert_re="$(grep -vE '^\s*(#|$)' "$SRC/revert-patches.txt" | while read -r a b; do
    case "$a" in until:*) if [ "$ID" -lt "${a#until:}" ]; then echo "$b"; fi ;; *) echo "$a" ;; esac
done | paste -sd'|')"
revert=()
mkdir -p /usr/local/share/php-patches
applied=/usr/local/share/php-patches/$MM.txt
: > "$applied"
apply() { # <file> <label>
    if ! patch -d /usr/src/php -p1 -N -s --no-backup-if-mismatch < "$1"; then
        echo "!!! patch $2 does not apply to PHP $RELEASE" >&2
        exit 1
    fi
    # the advisories a patch fixes, from its header ("Fix GHSA-w8hw-w9fx-j79w (CVE-2026-109618)"), only when it
    # changes code: patches that add or adapt tests for an advisory name it too
    local ids=""
    if grep -E '^\+\+\+ b/' "$1" | sed 's|^+++ b/||' | grep -qvE '(^|/)tests?/|\.phpt$|^NEWS$'; then
        ids=$(sed -n '1,/^---$/p' "$1" | grep -oiE 'GHSA(-[2-9cfghjmpqrvwx]{4}){3}|CVE-[0-9]{4}-[0-9]{4,}' | sort -fu | tr '\n' ' ' || true)
    fi
    printf '%s\t%s\n' "$2" "${ids% }" >> "$applied"
}
n_skip=0
while read -r p _; do
    case "$p" in ''|\#*) continue ;; esac
    if [[ "${p#[0-9][0-9][0-9][0-9]-}" =~ $revert_re ]]; then
        patch -d /usr/src/php -p1 -N -s --no-backup-if-mismatch < "$PB/$p" || { echo "!!! patch $p does not apply" >&2; exit 1; }
        revert+=("$p")
        continue
    fi
    if [[ "${p#[0-9][0-9][0-9][0-9]-}" =~ $skip_re ]]; then n_skip=$((n_skip + 1)); continue; fi
    apply "$PB/$p" "php-builder/$p"
done < "$PB/series"
for ((i = ${#revert[@]} - 1; i >= 0; i--)); do
    p="${revert[$i]}"
    patch -d /usr/src/php -p1 -R -s --no-backup-if-mismatch < "$PB/$p" || { echo "!!! patch $p does not reverse-apply" >&2; exit 1; }
    n_skip=$((n_skip + 1))
done
if [ -d "$SRC/patches/$MM" ]; then
    for p in "$SRC/patches/$MM"/*.patch; do
        if [ -e "$p" ]; then apply "$p" "openpanel/${p##*/}"; fi
    done
fi
# Debian's phpize (system libtool patches, PHP < 7.2) looks for the libtool m4 files under its own prefix (/usr,
# ours is /usr/local) and copies shtool from the Debian package; keep the shtool PHP installs in its build dir
sed -i -e 's|^aclocaldir="$prefix/share/aclocal"|aclocaldir="/usr/share/aclocal"|' \
       -e '/^FILES_BUILD=/s|/usr/bin/shtool|shtool|' /usr/src/php/scripts/phpize.in
echo "==> applied $(wc -l < "$applied") patches, skipped $n_skip Debian packaging patches"
rm -rf /tmp/php-builder /tmp/php-builder.tar.gz

# patches touch configure.ac / config.m4, regenerate configure
cd /usr/src/php
find . -name '*.rej' -delete
# The series switches libxml/freetype detection to PKG_CHECK_MODULES. PHP 7.4+ ships build/pkg.m4, < 7.2 runs aclocal
# (system libtool patches, see skip-patches.txt); 7.2/7.3 buildconf only reads acinclude.m4, so pkg.m4 goes there,
# which covers buildconf and phpize builds of bundled extensions later.
if [ "$ID" -ge 70200 ] && [ "$ID" -lt 70400 ] && ! grep -q 'AC_DEFUN(\[PKG_CHECK_MODULES' acinclude.m4; then
    cat /usr/share/aclocal/pkg.m4 >> acinclude.m4
fi
./buildconf --force
# the tarball docker-php-source extracts later: the patched tree, before any build output
tar -cJf /usr/src/php.tar.xz -C /usr/src php
touch /usr/src/php/.docker-extracted

# ---------------------------------------------------------------------------
# 2. configure + build (flags of the last official php:<ver>-fpm image for this version)
# ---------------------------------------------------------------------------
# Old PHP doesn't build cleanly with gcc 14 / ICU 76 / OpenSSL 3; extensions compiled later (install-php-extensions,
# phpaddmod) need the same flags, so they live in a file both source.
cat > /usr/local/etc/php-build.env <<EOF
# compiler flags for building PHP $MM extensions on Debian $(. /etc/os-release; echo "$VERSION_CODENAME") (sourced by setup.sh and phpaddmod)
export CFLAGS="$PHP_CFLAGS -fpermissive -Wno-error=incompatible-pointer-types -Wno-error=int-conversion -Wno-deprecated-declarations -DOPENSSL_SUPPRESS_DEPRECATED"
export CXXFLAGS="$PHP_CFLAGS -fpermissive -std=c++17 -Wno-error=narrowing -Wno-deprecated-declarations -DOPENSSL_SUPPRESS_DEPRECATED"
export CPPFLAGS="$PHP_CPPFLAGS"
export LDFLAGS="$PHP_LDFLAGS"
# configure scripts generated with the system libtool (PHP < 7.2) don't detect sed themselves
export SED="$(command -v sed)"
# ICU 75+ headers need C++17; intl's config.m4 adds its own -std=c++11 and appends ICU_CXXFLAGS after it
export ICU_CXXFLAGS="-std=c++17"
EOF
. /usr/local/etc/php-build.env

gnuArch="$(dpkg-architecture --query DEB_BUILD_GNU_TYPE)"
debMultiarch="$(dpkg-architecture --query DEB_BUILD_MULTIARCH)"
[ -d /usr/include/curl ] || ln -sT "/usr/include/$debMultiarch/curl" /usr/local/include/curl

args=(
    --build="$gnuArch"
    --with-config-file-path="$PHP_INI_DIR"
    --with-config-file-scan-dir="$PHP_INI_DIR/conf.d"
    --enable-option-checking=fatal
    --with-mhash
    --enable-ftp
    --enable-mbstring
    --enable-mysqlnd
    --with-curl
    --with-openssl
    --with-zlib
    --with-pdo-sqlite=/usr
    --with-sqlite3=/usr
    --with-libdir="lib/$debMultiarch"
    --disable-cgi
    --enable-fpm
    --with-fpm-user=www-data
    --with-fpm-group=www-data
)
if [ "$ID" -ge 70000 ]; then args+=(--disable-phpdbg); fi
if [ "$ID" -ge 70200 ]; then args+=(--with-pic --with-password-argon2 --with-sodium=shared); fi
if [ "$ID" -ge 70300 ]; then args+=(--with-iconv --with-readline); else args+=(--with-libedit); fi
if [ "$ID" -ge 70400 ]; then args+=(--with-pear); fi

./configure "${args[@]}"
make -j "$(nproc)"
find . -type f -name '*.a' -delete
make install
find /usr/local -type f -perm '/0111' -exec sh -c 'strip --strip-all "$@" 2>/dev/null || :' -- '{}' +
make clean
cp -v php.ini-* "$PHP_INI_DIR/"
cd /
docker-php-source delete

# pecl channel definitions (https://github.com/docker-library/php/issues/443)
pecl update-channels || true
rm -rf /tmp/pear ~/.pearrc
if [ "$ID" -ge 70200 ]; then docker-php-ext-enable sodium; fi

# ---------------------------------------------------------------------------
# 3. php-fpm config, as the official images write it
# ---------------------------------------------------------------------------
cd /usr/local/etc
if [ -d php-fpm.d ]; then
    sed 's!=NONE/!=!g' php-fpm.conf.default > php-fpm.conf
    cp php-fpm.d/www.conf.default php-fpm.d/www.conf
else
    # PHP 5.x has no include= by default
    mkdir php-fpm.d
    cp php-fpm.conf.default php-fpm.d/www.conf
    printf '[global]\ninclude=etc/php-fpm.d/*.conf\n' > php-fpm.conf
fi
{
    echo '[global]'
    echo 'error_log = /proc/self/fd/2'
    if [ "$ID" -ge 70300 ]; then echo 'log_limit = 8192'; fi
    echo
    echo '[www]'
    echo 'access.log = /proc/self/fd/2'
    echo 'clear_env = no'
    echo 'catch_workers_output = yes'
    if [ "$ID" -ge 70300 ]; then echo 'decorate_workers_output = no'; fi
} > php-fpm.d/docker.conf
printf '[global]\ndaemonize = no\n\n[www]\nlisten = 9000\n' > php-fpm.d/zz-docker.conf

mkdir -p /var/www/html && chown www-data:www-data /var/www/html && chmod 1777 /var/www/html
rm -rf /var/lib/apt/lists/*
php -v
echo "==> PHP $RELEASE built"
