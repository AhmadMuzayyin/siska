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
    STATE=$(php -r '
        $dsn = "mysql:host=".getenv("DB_HOST").";port=".getenv("DB_PORT").";dbname=".getenv("DB_DATABASE");
        try {
            $pdo = new PDO($dsn, getenv("DB_USERNAME"), getenv("DB_PASSWORD"));
        } catch (Throwable $e) {
            echo "migrate seed";
            exit;
        }

        $count = function (PDO $pdo, string $table): ?int {
            try {
                return (int) $pdo->query("SELECT COUNT(*) FROM `$table`")->fetchColumn();
            } catch (Throwable $e) {
                return null;
            }
        };

        $migrations = $count($pdo, "migrations");
        $users = $count($pdo, "users");

        echo ($migrations === null || $migrations === 0) ? "migrate " : "";
        echo ($users === null || $users === 0) ? "seed" : "";
    ')

    case "$STATE" in
        *migrate*)
            log "Belum ada migrasi yang tercatat: menjalankan migrate."
            php artisan migrate --force --no-interaction
            ;;
        *)
            if [ "$AUTO_MIGRATE" = "true" ]; then
                log "AUTO_MIGRATE=true: menjalankan migrasi yang tertunda."
                php artisan migrate --force --no-interaction
            else
                log "AUTO_MIGRATE=false: migrasi dilewati."
            fi
            ;;
    esac

    case "$STATE" in
        *seed*)
            log "Tabel users masih kosong: menjalankan seeder."
            if ! php artisan db:seed --force --no-interaction; then
                log "Seeder gagal. Perbaiki sebabnya, lalu jalankan: php artisan db:seed --force"
                exit 1
            fi
            ;;
        *)
            log "Data pengguna sudah ada: seeder dilewati."
            ;;
    esac

    php artisan storage:link --force >/dev/null 2>&1 || true
fi

php artisan config:cache
php artisan route:cache
php artisan view:cache
php artisan event:cache

exec "$@"
