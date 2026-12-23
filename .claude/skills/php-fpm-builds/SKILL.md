---
name: php-fpm-builds
description: Use when a "Build and publish" run of openpanel/php-fpm fails, when an extension is missing from an image, or when changing versions, pins or extensions in build/setup.sh. Has the TODO list of temporary pins and how to diagnose and test builds.
---

# openpanel/php-fpm builds

## TODO: temporary workarounds to remove

Check these when working on the builds. Delete the item here together with the workaround.

- [ ] **redis pinned to 6.4.0 on PHP 7.4+** (`pkg()` in `build/setup.sh`, since 2026-12-23).
      Remove when https://github.com/mlocati/docker-php-extension-installer/issues/1414 is fixed and released.
      Until then the pin also holds back newer redis releases, so bump it by hand.
- [ ] **igbinary, msgpack, yaml on PHP 8.6**: the PECL releases don't build on 8.6, the fixes are only in git.
      Branch `php86-pecl-git` builds them from pinned commits. Check whether it was merged (`8.6:` lines in `pkg()`).
      Remove each line once PECL has a newer release that builds:
  - igbinary > 3.2.17RC1, https://github.com/igbinary/igbinary/issues/428
  - msgpack > 3.0.1, https://github.com/msgpack/msgpack-php/issues/195
  - yaml > 2.3.0, https://github.com/php/pecl-file_formats-yaml/issues/111
- [ ] **`PECL_PENDING="8.6"`** in `build/setup.sh`: empty it once all of `OPTIONAL` build on 8.6 on both architectures,
      so a missing extension fails the build again.

Current PECL versions:

    for e in igbinary msgpack yaml redis; do echo "$e stable=$(curl -s https://pecl.php.net/rest/r/$e/stable.txt) latest=$(curl -s https://pecl.php.net/rest/r/$e/latest.txt)"; done

## Things to know

- **A green 8.6 build can lack extensions.** Versions in `PECL_PENDING` skip a PECL extension that fails, and `test.sh`
  only prints `WARN ext <name> missing`. On 2026-12-23 8.6 arm64 was published without redis while amd64 had it.
  Look in the log, not at the job's color.
- **The same extension can fail on one architecture only.** PECL's `stable.txt` can answer differently between requests,
  so a passing re-run doesn't prove the cause is gone.
- **`Cannot find php_phpser_api.h`** (redis): install-php-extensions passes its answers to pecl by position. If it thinks it
  installs 6.3.0 but pecl takes 6.4.0, the new phpser prompt shifts them and phpser gets `yes`. An explicit version avoids it.
- PHP < 7.4 gets an older redis chosen by install-php-extensions, don't pin it there.
- `publish <version>` failing with "missing an architecture" is a consequence, look at the build jobs. The old tag stays.

## Diagnose

    gh run view <run> --log-failed > fail.log      # the logs are big, save and then grep
    grep -nE "error:|Cannot find|!!!|WARN" fail.log

For jobs that passed: `gh run view --job <job id> --log`, then grep `WARNING:`, `WARN ext`, `downloading <ext>`.

## Test a change

Only `main` publishes. A run on another branch builds and tests both architectures without publishing:

    gh workflow run build.yml --ref <branch> -f versions="8.5 8.6"

A push to `main` that touches `build/`, `Dockerfile`, `rootfs/`, `patches/`, `versions.txt`, `test.sh` or `build.yml` rebuilds
and publishes every version.

To build an extension from git: `install-php-extensions owner/repo@<full commit sha>`. Pin a commit, not a branch.
