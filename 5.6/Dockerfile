FROM php:5.6-alpine

LABEL maintainer="David Zapata <jdavid.zapatab@gmail.com>"

# Install-php-extensions script
COPY --from=mlocati/php-extension-installer /usr/bin/install-php-extensions /usr/local/bin/

# Install composer (Composer 2.2 is the last version supporting PHP 5.6)
COPY --from=composer:2.2 /usr/bin/composer /usr/bin/composer

# Install PHP extensions
RUN set -eux; \
    apk update; \
    apk upgrade; \
    chmod +x /usr/local/bin/install-php-extensions; \
    install-php-extensions \
        mcrypt \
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
    rm -rf /tmp/* /var/cache/apk/*

WORKDIR /var/www
COPY --chown=www-data:www-data . /var/www
VOLUME /var/www

# Use non-root user
USER www-data

EXPOSE 80 8000

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD php -v || exit 1

CMD ["bash"]
