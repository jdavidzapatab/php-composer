# Builder stage: Compile PHP extensions using official Alpine PHP 8.4 image
FROM docker.io/library/php:8.4-cli-alpine AS builder

COPY --from=docker.io/mlocati/php-extension-installer:2 /usr/bin/install-php-extensions /usr/local/bin/

RUN set -eux; \
    apk upgrade --no-cache; \
    install-php-extensions \
        xdebug \
        intl \
        gd \
        zip \
        bcmath \
        pdo_mysql \
        pdo_pgsql \
        soap \
        redis \
        pcntl \
        mongodb \
        sockets; \
    # Keep Xdebug installed but disabled by default (enable at runtime via: php -dzend_extension=xdebug)
    mv /usr/local/etc/php/conf.d/docker-php-ext-xdebug.ini /usr/local/etc/php/conf.d/docker-php-ext-xdebug.ini.disabled; \
    # Auto-discover exact runtime shared library dependencies across arm64 and amd64
    scanelf --needed --nobanner --format '%n#p' \
        /usr/local/bin/php \
        /usr/local/lib/php/extensions/*/*.so \
        | tr ',' '\n' \
        | sort -u \
        | awk 'NF && $1 !~ /^libc\.musl/ { print "so:" $1 }' \
        > /tmp/runtime-deps.txt

# Final stage: Minimal Alpine runtime (no compilers, headers, php-cgi, phpdbg, or /usr/src)
FROM docker.io/library/alpine:3.24

LABEL maintainer="David Zapata <jdavid.zapatab@gmail.com>"
LABEL org.opencontainers.image.base.name="docker.io/library/alpine:3.24"
LABEL org.opencontainers.image.source="https://github.com/jdavidzapatab/php-composer"

COPY --from=builder /usr/local/bin/php /usr/local/bin/php
COPY --from=builder /usr/local/lib/php/extensions/ /usr/local/lib/php/extensions/
COPY --from=builder /usr/local/etc/php/ /usr/local/etc/php/
COPY --from=builder /tmp/runtime-deps.txt /tmp/runtime-deps.txt
COPY --from=docker.io/library/composer:2 /usr/bin/composer /usr/bin/composer

RUN set -eux; \
    apk upgrade --no-cache; \
    apk add --no-cache \
        ca-certificates \
        tzdata \
        git \
        icu-data-full \
        $(cat /tmp/runtime-deps.txt); \
    rm -f /tmp/runtime-deps.txt; \
    addgroup -g 65532 -S nonroot; \
    adduser -u 65532 -S -G nonroot -h /home/nonroot nonroot; \
    mkdir -p /var/www /home/nonroot/.composer; \
    chown -R nonroot:nonroot /var/www /home/nonroot

ENV PHP_INI_DIR=/usr/local/etc/php
ENV COMPOSER_HOME=/home/nonroot/.composer

WORKDIR /var/www
VOLUME /var/www

USER nonroot

EXPOSE 8000

ENTRYPOINT []
CMD ["sh"]
