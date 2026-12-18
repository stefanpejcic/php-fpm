# openpanel/php-fpm - slim Debian php-fpm images for OpenPanel
# https://github.com/stefanpejcic/php-fpm

ARG BASE_TAG=8.5-fpm-trixie
# the workflow passes the per-architecture image by digest (amd64/php, arm64v8/php), see build.yml
ARG BASE_IMAGE=php:${BASE_TAG}
# official: start from php:${BASE_TAG}. src: build PHP from source on debian:${SRC_DEBIAN}-slim with security
# backports (EOL versions the official images no longer rebuild, see build/src/)
ARG BASE_KIND=official
ARG SRC_DEBIAN=trixie
ARG COMPOSER_VERSION=2

FROM composer/composer:${COMPOSER_VERSION}-bin AS composer
FROM mlocati/php-extension-installer:2 AS ipe

FROM ${BASE_IMAGE} AS base-official

FROM debian:${SRC_DEBIAN}-slim AS base-src
ARG PHP_VERSION
# same environment as the official php images (+ libtool: phpize of PHP < 7.2 uses the system libtool)
ENV PHPIZE_DEPS="autoconf dpkg-dev file g++ gcc libc-dev libtool make pkg-config re2c" \
    PHP_INI_DIR=/usr/local/etc/php \
    PHP_CFLAGS="-fstack-protector-strong -fpic -fpie -O2 -D_LARGEFILE_SOURCE -D_FILE_OFFSET_BITS=64" \
    PHP_CPPFLAGS="-fstack-protector-strong -fpic -fpie -O2 -D_LARGEFILE_SOURCE -D_FILE_OFFSET_BITS=64" \
    PHP_LDFLAGS="-Wl,-O1 -pie"
COPY build/src/docker-php-* /usr/local/bin/
COPY build/src/ /tmp/src/
COPY patches/ /tmp/src/patches/
RUN mkdir -p "$PHP_INI_DIR/conf.d" && bash /tmp/src/build-php.sh && rm -rf /tmp/src

# ---- build: php base + extensions, then the compiler toolchain is removed ----
FROM base-${BASE_KIND} AS build
COPY --from=ipe /usr/bin/install-php-extensions /usr/local/bin/install-php-extensions
COPY --from=composer /composer /usr/local/bin/composer
COPY build/setup.sh /tmp/setup.sh
RUN sh /tmp/setup.sh && rm -f /tmp/setup.sh
# scripts last, so changing them doesn't rebuild the extensions
COPY rootfs/ /

# ---- final: one flat layer, no gcc/perl/headers left behind ----
FROM scratch

ARG PHP_VERSION=8.5
ARG BASE_TAG
ARG BASE_NAME=docker.io/library/php:${BASE_TAG}
ARG VCS_REF=unknown
ARG BUILD_DATE=unknown

COPY --from=build / /

# php.handover: every start has its own socket and moves www.sock to it, opencli docker-update replaces these without downtime
LABEL org.opencontainers.image.title="openpanel/php-fpm:${PHP_VERSION}" \
      org.opencontainers.image.description="Slim Debian PHP-FPM ${PHP_VERSION} image for OpenPanel" \
      org.opencontainers.image.authors="Stefan Pejcic <stefan@pejcic.rs>" \
      org.opencontainers.image.vendor="OpenPanel" \
      org.opencontainers.image.url="https://github.com/stefanpejcic/php-fpm" \
      org.opencontainers.image.source="https://github.com/stefanpejcic/php-fpm" \
      org.opencontainers.image.documentation="https://github.com/stefanpejcic/php-fpm#readme" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.revision="${VCS_REF}" \
      org.opencontainers.image.created="${BUILD_DATE}" \
      org.opencontainers.image.base.name="${BASE_NAME}" \
      maintainer="Stefan Pejcic <stefan@pejcic.rs>" \
      com.openpanel.php.handover="1"

# same environment the official php images set (lost by FROM scratch)
ENV PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    PHP_VERSION=${PHP_VERSION} \
    PHP_INI_DIR=/usr/local/etc/php \
    PHPIZE_DEPS="autoconf dpkg-dev file g++ gcc libc-dev libtool make pkg-config re2c" \
    PHP_CFLAGS="-fstack-protector-strong -fpic -fpie -O2 -D_LARGEFILE_SOURCE -D_FILE_OFFSET_BITS=64" \
    PHP_CPPFLAGS="-fstack-protector-strong -fpic -fpie -O2 -D_LARGEFILE_SOURCE -D_FILE_OFFSET_BITS=64" \
    PHP_LDFLAGS="-Wl,-O1 -pie" \
    COMPOSER_ALLOW_SUPERUSER=1 \
    COMPOSER_HOME=/.composer

WORKDIR /var/www/html
STOPSIGNAL SIGQUIT
EXPOSE 9000

ENTRYPOINT ["openpanel-entrypoint"]
CMD ["php-fpm"]
