#!/bin/sh
set -e

ROLE="${CONTAINER_ROLE:-app}"
AUTO_MIGRATE="${AUTO_MIGRATE:-false}"

log() {
    echo "[siska][$ROLE] $1"
}

if [ -z "$APP_KEY" ]; then
    log "APP_KEY kosong. Isi dulu di environment stack, lalu deploy ulang."
    exit 1
fi

mkdir -p \
    storage/app/public \
    storage/framework/cache/data \
    storage/framework/sessions \
    storage/framework/views \
    storage/logs \
    bootstrap/cache
chown -R www-data:www-data storage bootstrap/cache

log "Menunggu database ${DB_HOST}:${DB_PORT}"
i=0
until php -r 'new PDO("mysql:host=".getenv("DB_HOST").";port=".getenv("DB_PORT"), getenv("DB_USERNAME"), getenv("DB_PASSWORD"));' >/dev/null 2>&1; do
    i=$((i + 1))
    if [ "$i" -ge 60 ]; then
        log "Database tidak merespons setelah 120 detik."
        exit 1
    fi
    sleep 2
done
log "Database siap."

if [ "$ROLE" = "app" ]; then
    HAS_DATA=$(php -r '
        try {
            $pdo = new PDO(
                "mysql:host=".getenv("DB_HOST").";port=".getenv("DB_PORT").";dbname=".getenv("DB_DATABASE"),
                getenv("DB_USERNAME"),
                getenv("DB_PASSWORD")
            );
            $rows = $pdo->query("SELECT COUNT(*) FROM migrations")->fetchColumn();
            echo $rows > 0 ? "yes" : "no";
        } catch (Throwable $e) {
            echo "no";
        }
    ')

    if [ "$HAS_DATA" = "no" ]; then
        log "Database masih kosong: menjalankan migrate + seed."
        php artisan migrate --force --seed --no-interaction
    else
        log "Database sudah berisi data: seed dilewati."
        if [ "$AUTO_MIGRATE" = "true" ]; then
            log "AUTO_MIGRATE=true: menjalankan migrasi yang tertunda."
            php artisan migrate --force --no-interaction
        else
            log "AUTO_MIGRATE=false: migrasi dilewati."
        fi
    fi

    php artisan storage:link --force >/dev/null 2>&1 || true
fi

php artisan config:cache
php artisan route:cache
php artisan view:cache
php artisan event:cache

exec "$@"
