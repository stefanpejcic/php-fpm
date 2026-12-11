# Own patches for PHP versions built from source

PHP versions marked `src:<debian>` in `versions.txt` (the EOL ones) are built from the upstream tarball with
the security backports from [php-builder](https://github.com/shivammathur/php-builder) (`build/src/php-builder.ref`).
A fix that isn't there yet goes in `patches/<minor>/NNNN-short-name.patch` (`git format-patch` output against
the upstream `php-<release>` tag, applied with `patch -p1` after the php-builder series, in name order).

Rules for a patch here:
- it carries a regression test (`.phpt`) that fails without the patch and passes with it;
- the file name or the commit message names the GHSA/CVE it fixes;
- drop it once the same fix lands in the php-builder series (the build fails when a patch no longer applies).
