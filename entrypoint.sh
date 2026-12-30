#!/bin/sh

set -e

PORT="${PORT:-10000}"

echo "Configuring Nginx to listen on port ${PORT}..."
sed "s/__PORT__/${PORT}/g" /etc/nginx/templates/default.conf.template > /etc/nginx/conf.d/default.conf

echo "Setting correct storage and bootstrap/cache permissions..."
mkdir -p /var/www/storage/framework/sessions \
         /var/www/storage/framework/views \
         /var/www/storage/framework/cache \
         /var/www/storage/logs \
         /var/www/bootstrap/cache
chown -R www-data:www-data /var/www/storage /var/www/bootstrap/cache
chmod -R 775 /var/www/storage /var/www/bootstrap/cache

# Fail fast with a clear message if no remote database is configured on Render
if [ "${DB_CONNECTION}" = "mysql" ] || [ "${DB_CONNECTION}" = "pgsql" ]; then
    if [ -z "${DB_URL}" ] && { [ -z "${DB_HOST}" ] || [ "${DB_HOST}" = "127.0.0.1" ] || [ "${DB_HOST}" = "localhost" ]; }; then
        echo "ERROR: DB_CONNECTION is '${DB_CONNECTION}', but no remote DB_URL or DB_HOST is configured."
        echo "On Render, attach a PostgreSQL database and set DB_CONNECTION=pgsql + DB_URL=<Internal Database URL>,"
        echo "or configure DB_HOST/DB_URL to point to an external hosted database."
        exit 1
    fi
fi

echo "Running database migrations..."
php artisan migrate --force

if [ "${RUN_SEEDERS:-true}" = "true" ]; then
    echo "Running database seeders..."
    php artisan db:seed --force
fi

echo "Caching Laravel configuration, routes, and views..."
php artisan optimize:clear
php artisan optimize

echo "Validating Nginx configuration..."
nginx -t

echo "Starting PHP-FPM..."
php-fpm -D

echo "Starting Nginx on port ${PORT}..."
exec nginx -g "daemon off;"
