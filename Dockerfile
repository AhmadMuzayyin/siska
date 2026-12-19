# ---- Base ----
FROM dunglas/frankenphp:1-php8.5-alpine AS base

ENV TZ=Asia/Jakarta

RUN install-php-extensions \
        pdo_mysql \
        gd \
        zip \
        intl \
        bcmath \
        exif \
        pcntl \
        opcache \
    && apk add --no-cache tzdata \
    && cp /usr/share/zoneinfo/$TZ /etc/localtime \
    && echo $TZ > /etc/timezone

# ---- Vendor ----
FROM base AS vendor

ENV COMPOSER_ALLOW_SUPERUSER=1

COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

WORKDIR /app

COPY composer.json composer.lock ./

RUN composer install \
    --no-dev \
    --no-scripts \
    --no-autoloader \
    --no-interaction \
    --prefer-dist \
    --no-progress

COPY . .

RUN composer dump-autoload --no-dev --optimize --classmap-authoritative \
    && find vendor -type d \( -name tests -o -name test -o -name Tests -o -name docs -o -name doc -o -name examples -o -name .github \) -prune -exec rm -rf {} + \
    && find vendor -type f \( -name '*.md' -o -name 'phpunit.xml*' -o -name '.php-cs-fixer*' -o -name '*.dist' \) -delete

# ---- Assets ----
FROM node:22-alpine AS assets

WORKDIR /app

COPY package.json package-lock.json ./

RUN npm ci

COPY --from=vendor /app/vendor ./vendor
COPY vite.config.js ./
COPY resources ./resources
COPY public ./public

RUN npm run build

# ---- Runtime ----
FROM base

ENV SERVER_NAME=:80 \
    APP_ENV=production \
    APP_DEBUG=false

RUN mv "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini" \
    && printf '%s\n' \
        'opcache.enable=1' \
        'opcache.memory_consumption=192' \
        'opcache.max_accelerated_files=20000' \
        'opcache.validate_timestamps=0' \
        'upload_max_filesize=64M' \
        'post_max_size=64M' \
        'memory_limit=512M' \
        'max_execution_time=120' \
        'date.timezone=Asia/Jakarta' \
        > "$PHP_INI_DIR/conf.d/zz-siska.ini"

WORKDIR /app

COPY . .
COPY --from=vendor /app/vendor ./vendor
COPY --from=vendor /app/bootstrap/cache ./bootstrap/cache
COPY --from=assets /app/public/build ./public/build

RUN mkdir -p storage/app/public storage/framework/cache/data storage/framework/sessions storage/framework/views storage/logs bootstrap/cache \
    && chown -R www-data:www-data storage bootstrap/cache

COPY docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh
RUN chmod +x /usr/local/bin/docker-entrypoint.sh

HEALTHCHECK --interval=30s --timeout=5s --start-period=180s --retries=5 \
    CMD php -r '$c = @file_get_contents("http://127.0.0.1/up"); exit($c === false ? 1 : 0);'

ENTRYPOINT ["docker-entrypoint.sh"]
CMD ["frankenphp", "run", "--config", "/etc/frankenphp/Caddyfile"]
