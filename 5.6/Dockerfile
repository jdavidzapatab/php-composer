# Legacy PHP 5.6 (EOL since Dec 2018; Alpine 3.8 EOL since May 2020).
# Provided strictly for maintaining legacy projects; not recommended for new workloads.
FROM docker.io/library/php:5.6-alpine AS builder

COPY --from=docker.io/mlocati/php-extension-installer:2 /usr/bin/install-php-extensions /usr/local/bin/

RUN set -eux; \
    apk upgrade --no-cache; \
    chmod +x /usr/local/bin/install-php-extensions; \
    install-php-extensions \
        mcrypt \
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
    scanelf --needed --nobanner --format '%n#p' \
        /usr/local/bin/php \
        /usr/local/lib/php/extensions/*/*.so \
        | tr ',' '\n' \
        | sort -u \
        | awk 'NF && $1 !~ /^libc\.musl/ { print "so:" $1 }' \
        > /tmp/runtime-deps.txt

# Final stage: Minimal Alpine 3.8 runtime (strips php-cgi, /usr/src, headers, and installer)
FROM docker.io/library/alpine:3.8

LABEL maintainer="David Zapata <jdavid.zapatab@gmail.com>"
LABEL org.opencontainers.image.base.name="docker.io/library/alpine:3.8"
LABEL org.opencontainers.image.source="https://github.com/jdavidzapatab/php-composer"

COPY --from=builder /usr/local/bin/php /usr/local/bin/php
COPY --from=builder /usr/local/lib/php/extensions/ /usr/local/lib/php/extensions/
COPY --from=builder /usr/local/etc/php/ /usr/local/etc/php/
COPY --from=builder /tmp/runtime-deps.txt /tmp/runtime-deps.txt
# Composer 2.2 is the last version supporting PHP 5.6
COPY --from=docker.io/library/composer:2.2 /usr/bin/composer /usr/bin/composer

RUN set -eux; \
    apk upgrade --no-cache; \
    apk add --no-cache \
        ca-certificates \
        tzdata \
        git \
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
