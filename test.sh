#!/bin/bash
# Smoke test an image: ./test.sh openpanel/php-fpm:8.4
# Starts it with defaults (root pool, memory limit) and checks fpm, extensions, phpaddmod, composer.
set -euo pipefail
IMG="${1:?usage: $0 <image>}"
RT="${RT:-$(command -v docker || command -v podman)}"
NAME="phpfpm-test-$$"
SOCKDIR="$(mktemp -d)"; chmod 777 "$SOCKDIR"
trap '$RT rm -f "$NAME" "$NAME-sock" "$NAME-a" "$NAME-b" >/dev/null 2>&1 || true; $RT run --rm -v "$SOCKDIR:/s" --entrypoint sh "$IMG" -c "rm -rf /s/*" >/dev/null 2>&1 || true; rm -rf "$SOCKDIR"' EXIT

fail() { echo "FAIL: $*" >&2; $RT logs "$NAME" 2>&1 | tail -20 >&2; exit 1; }

# Startup time: from `run` until port 9000 accepts a connection, probed from the host on the container's IP every
# 5 ms. Without a reachable IP (rootless podman, Docker Desktop) only checks that it listens, without a time.
ms() { echo $(( $(date +%s%N) / 1000000 )); }
t0=$(ms)
$RT run -d --name "$NAME" -m 512m "$IMG" >/dev/null
ip="$($RT inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}} {{end}}' "$NAME" 2>/dev/null | awk '{print $1}')"
ready=""
if [ -n "$ip" ] && timeout 10 bash -c 'until (exec 3<>"/dev/tcp/$0/9000") 2>/dev/null; do sleep 0.005; done' "$ip"; then
    ready=$(( $(ms) - t0 ))
fi
for i in $(seq 1 50); do
    $RT exec "$NAME" sh -c "awk '\$4 == \"0A\"' /proc/net/tcp /proc/net/tcp6 2>/dev/null | grep -q ." 2>/dev/null && break
    sleep 0.1
done
$RT exec "$NAME" sh -c "awk '\$4 == \"0A\"' /proc/net/tcp /proc/net/tcp6 | grep -q ." || fail "php-fpm is not listening"
if [ -n "$ready" ]; then
    echo "ok   accepting connections ${ready}ms after run"
    [ -z "${STARTUP_FILE:-}" ] || echo "$ready" > "$STARTUP_FILE"
else
    echo "ok   listening (container IP not reachable from here, startup time not measured)"
fi

mods="$($RT exec "$NAME" php -m | tr '[:upper:]' '[:lower:]')"
for e in bcmath calendar exif ftp gd gettext intl mysqli pcntl pdo_mysql pdo_pgsql pgsql tidy zip uuid sodium "zend opcache" igbinary msgpack apcu yaml redis; do
    [ "$e" = sodium ] && e="sodium|libsodium"
    grep -qxE "$e" <<<"$mods" && echo "ok   ext $e" || echo "WARN ext $e missing"
done
$RT exec "$NAME" sh -c 'ps -eo user=,args= | grep "[p]ool www" | awk "{print \$1}" | sort -u' | grep -qx root || fail "workers are not running as root"
echo "ok   workers run as root"
$RT exec "$NAME" sh -c 'cat /usr/local/etc/php-fpm.d/zz-runtime.conf' | grep -q "max_children = 7" || fail "pool not sized for 512m"
echo "ok   pool sized from cgroup"
$RT exec "$NAME" composer --version >/dev/null 2>&1 && echo "ok   composer" || fail composer
$RT exec "$NAME" sh -c 'for d in /proc/[0-9]*; do case "$(tr "\0" " " < $d/cmdline 2>/dev/null)" in "php-fpm: master"*) kill -USR2 ${d#/proc/} && exit 0;; esac; done; exit 1' || fail "USR2 reload"
echo "ok   USR2 reload"
$RT exec "$NAME" phpaddmod calendar | grep -q "already installed" && echo "ok   phpaddmod (skip installed)"
# socket mode, as `opencli php-listen socket` sets it
$RT run -d --name "$NAME-sock" -e PHPFPM_LISTEN=socket "$IMG" >/dev/null
# explicit user and flag on the command line must keep working too
$RT run --rm -e APP_USER=root -e APP_GROUP=root -e APP_UID=1003 -e APP_GID=1003 "$IMG" php-fpm --allow-to-run-as-root -t >/dev/null 2>&1 || fail "explicit APP_USER + --allow-to-run-as-root"
echo "ok   explicit APP_USER + --allow-to-run-as-root"
ok=0
for i in $(seq 1 50); do
    $RT exec "$NAME-sock" sh -c "awk '\$8 ~ /^\/run\/php\/php-fpm-[0-9.]+\/www.sock/' /proc/net/unix | grep -q ." 2>/dev/null && { ok=1; break; }
    sleep 0.1
done
$RT rm -f "$NAME-sock" >/dev/null 2>&1
[ $ok = 1 ] && echo "ok   socket mode (PHPFPM_LISTEN=socket)" || fail "socket mode"
# two containers on one socket dir: the second takes www.sock over, stopping the first leaves it there
link() { find "$SOCKDIR" -name www.sock -printf '%l'; }
moved() { for i in $(seq 1 100); do l="$(link)"; [ -n "$l" ] && [ "$l" != "$1" ] && return 0; sleep 0.1; done; return 1; }
$RT run -d --name "$NAME-a" -e PHPFPM_LISTEN=socket -v "$SOCKDIR:/run/php" "$IMG" >/dev/null
moved "" || fail "www.sock is not a link to the container's own socket"
first="$(link)"
$RT run -d --name "$NAME-b" -e PHPFPM_LISTEN=socket -v "$SOCKDIR:/run/php" "$IMG" >/dev/null
moved "$first" || fail "the second container didn't take www.sock over"
second="$(link)"
$RT stop -t 10 "$NAME-a" >/dev/null
[ "$(link)" = "$second" ] && [ -S "$(find "$SOCKDIR" -name "$second")" ] || fail "stopping the first container broke www.sock"
echo "ok   socket handover between two containers"
if [ "${FULL:-0}" = 1 ]; then
    if $RT exec "$NAME" phpaddmod soap > /tmp/phpaddmod.$$ 2>&1 && $RT exec "$NAME" php -m | grep -qx soap; then
        echo "ok   phpaddmod soap"
    else
        tail -30 /tmp/phpaddmod.$$ >&2; fail "phpaddmod soap"
    fi
    rm -f /tmp/phpaddmod.$$
fi
echo "PASS $IMG"
