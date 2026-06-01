# Builder stage: Use official PHP image to compile extensions
FROM php:8.5-cli AS builder

# Install-php-extensions script
COPY --from=mlocati/php-extension-installer /usr/bin/install-php-extensions /usr/local/bin/

# Install PHP extensions
RUN set -eux; \
    install-php-extensions \
        xdebug \
        gd \
        zip \
        bcmath \
        pdo_mysql \
        pdo_pgsql \
        soap \
        redis \
        pcntl \
        mongodb \
        sockets

# Final stage: Use Docker Hardened Image
FROM dhi.io/php:8.5-dev

LABEL maintainer="David Zapata <jdavid.zapatab@gmail.com>"
LABEL org.opencontainers.image.base.name="dhi.io/php:8.5-dev"

ENV DEBIAN_FRONTEND=noninteractive

# Install composer
COPY --from=composer:latest /usr/bin/composer /usr/bin/composer

# Copy extensions from builder
# PHP 8.5 extension dir: no-debug-non-zts-20250925
COPY --from=builder /usr/local/lib/php/extensions/no-debug-non-zts-20250925/ /opt/php-8.5/lib/php/extensions/no-debug-non-zts-20250925/
COPY --from=builder /usr/local/etc/php/conf.d/docker-php-ext-* /opt/php-8.5/etc/php/conf.d/

# Install runtime dependencies for the extensions and cleanup
RUN set -eux; \
    apt-get update; \
    apt-get install -y --fix-broken; \
    apt-get install -y --no-install-recommends \
        libfreetype6 \
        libjpeg62-turbo \
        libpng16-16t64 \
        libxpm4 \
        libwebp7 \
        libavif16 \
        libzip5 \
        libpq5 \
        libxml2 \
        libsnappy1v5 \
    ; \
    rm -f /opt/php-8.5/etc/php/conf.d/docker-php-ext-sodium.ini; \
    rm -f /opt/php-8.5/etc/php/conf.d/docker-php-ext-opcache.ini; \
    apt-get purge -y g++ g++-14 g++-aarch64-linux-gnu g++-14-aarch64-linux-gnu libtool libstdc++-14-dev libc6-dev linux-libc-dev; \
    apt-get autoremove -y; \
    apt-get clean; \
    rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/* /usr/share/doc/* /usr/share/man/*

WORKDIR /var/www
COPY --chown=nonroot:nonroot . /var/www
VOLUME /var/www

# Use non-root user
USER nonroot

EXPOSE 80 8000

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD php -v || exit 1

ENTRYPOINT []
CMD ["bash"]
