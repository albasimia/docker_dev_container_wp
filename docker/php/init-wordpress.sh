#!/usr/bin/env bash
set -euo pipefail

XDEBUG_SO_PATH="$(find /usr/local/lib/php/extensions/ -name xdebug.so | head -n 1 || true)"
XDEBUG_INI="/usr/local/etc/php/conf.d/docker-php-ext-xdebug.ini"

if [ "${XDEBUG_ENABLED:-0}" = "1" ] && [ -n "${XDEBUG_SO_PATH}" ]; then
  cat > "${XDEBUG_INI}" <<XEOF
zend_extension=${XDEBUG_SO_PATH}
xdebug.mode=${XDEBUG_MODE:-debug,develop}
xdebug.start_with_request=yes
xdebug.client_host=${XDEBUG_CLIENT_HOST:-host.docker.internal}
xdebug.client_port=${XDEBUG_CLIENT_PORT:-9003}
XEOF
else
  rm -f "${XDEBUG_INI}" || true
fi

cd /var/www/html

if [ ! -f index.php ] || [ ! -f wp-includes/version.php ]; then
  echo "Downloading WordPress ja ${WP_VERSION}..."
  tmp_dir="$(mktemp -d)"
  curl -L "https://ja.wordpress.org/wordpress-${WP_VERSION}-ja.tar.gz" -o "${tmp_dir}/wordpress-ja.tar.gz"
  tar -xzf "${tmp_dir}/wordpress-ja.tar.gz" -C "${tmp_dir}"
  shopt -s dotglob
  cp -R "${tmp_dir}/wordpress/"* /var/www/html/
  rm -rf "${tmp_dir}"
fi

mkdir -p /var/www/html/wp-content/uploads

if [ ! -f wp-config.php ] && [ -f wp-config-sample.php ]; then
  cp wp-config-sample.php wp-config.php

  sed -i "s/database_name_here/${MYSQL_DATABASE}/" wp-config.php
  sed -i "s/username_here/${MYSQL_USER}/" wp-config.php
  sed -i "s/password_here/${MYSQL_PASSWORD}/" wp-config.php
  sed -i "s/localhost/${DB_HOST}/" wp-config.php

  sed -i "s/'DB_CHARSET', 'utf8'/'DB_CHARSET', '${DB_CHARSET}'/" wp-config.php
  sed -i "s/'DB_COLLATE', ''/'DB_COLLATE', '${DB_COLLATE}'/" wp-config.php
fi

chown -R www-data:www-data /var/www/html
