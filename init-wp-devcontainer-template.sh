#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="${1:-.}"

mkdir -p "${PROJECT_ROOT}/.devcontainer"
mkdir -p "${PROJECT_ROOT}/docker/php"
mkdir -p "${PROJECT_ROOT}/src"

cat > "${PROJECT_ROOT}/.env.example" <<'EOF'
COMPOSE_PROJECT_NAME=wp-dev

PHP_VERSION=8.3.21

# DB engine switch
DB_IMAGE=mariadb
DB_VERSION=10.5.25
# 例:
# DB_IMAGE=mysql
# DB_VERSION=8.4

WP_VERSION=6.9.4

APP_PORT=8080
DB_PORT=3306
PHPMYADMIN_PORT=8081
MAILPIT_UI_PORT=8025
MAILPIT_SMTP_PORT=1025

MYSQL_DATABASE=wordpress
MYSQL_USER=wp_user
MYSQL_PASSWORD=wp_password
MYSQL_ROOT_PASSWORD=root_password

DB_HOST=db
DB_CHARSET=utf8mb4
DB_COLLATE=

XDEBUG_ENABLED=0
XDEBUG_MODE=debug,develop
XDEBUG_CLIENT_PORT=9003
XDEBUG_CLIENT_HOST=host.docker.internal
EOF

cat > "${PROJECT_ROOT}/docker-compose.yml" <<'EOF'
services:
  app:
    build:
      context: ./docker/php
      args:
        PHP_VERSION: ${PHP_VERSION}
    container_name: ${COMPOSE_PROJECT_NAME}-app
    ports:
      - "${APP_PORT}:80"
    volumes:
      - ./src:/var/www/html
      - wp_uploads:/var/www/html/wp-content/uploads
    environment:
      WP_VERSION: ${WP_VERSION}
      DB_HOST: ${DB_HOST}
      MYSQL_DATABASE: ${MYSQL_DATABASE}
      MYSQL_USER: ${MYSQL_USER}
      MYSQL_PASSWORD: ${MYSQL_PASSWORD}
      DB_CHARSET: ${DB_CHARSET}
      DB_COLLATE: ${DB_COLLATE}
      XDEBUG_ENABLED: ${XDEBUG_ENABLED}
      XDEBUG_MODE: ${XDEBUG_MODE}
      XDEBUG_CLIENT_PORT: ${XDEBUG_CLIENT_PORT}
      XDEBUG_CLIENT_HOST: ${XDEBUG_CLIENT_HOST}
    depends_on:
      db:
        condition: service_healthy

  db:
    image: ${DB_IMAGE}:${DB_VERSION}
    container_name: ${COMPOSE_PROJECT_NAME}-db
    ports:
      - "${DB_PORT}:3306"
    environment:
      MYSQL_DATABASE: ${MYSQL_DATABASE}
      MYSQL_USER: ${MYSQL_USER}
      MYSQL_PASSWORD: ${MYSQL_PASSWORD}
      MYSQL_ROOT_PASSWORD: ${MYSQL_ROOT_PASSWORD}
    command:
      - --character-set-server=utf8mb4
      - --collation-server=utf8mb4_unicode_ci
    volumes:
      - db_data:/var/lib/mysql
    healthcheck:
      test: ["CMD", "healthcheck.sh", "--connect", "--innodb_initialized"]
      interval: 5s
      timeout: 5s
      retries: 20

  phpmyadmin:
    image: phpmyadmin:latest
    container_name: ${COMPOSE_PROJECT_NAME}-phpmyadmin
    ports:
      - "${PHPMYADMIN_PORT}:80"
    environment:
      PMA_HOST: ${DB_HOST}
      PMA_PORT: 3306
      PMA_ARBITRARY: 1
      UPLOAD_LIMIT: 64M
    depends_on:
      db:
        condition: service_healthy

  mailpit:
    image: axllent/mailpit:latest
    container_name: ${COMPOSE_PROJECT_NAME}-mailpit
    ports:
      - "${MAILPIT_UI_PORT}:8025"
      - "${MAILPIT_SMTP_PORT}:1025"

volumes:
  db_data:
  wp_uploads:
EOF

cat > "${PROJECT_ROOT}/docker/php/Dockerfile" <<'EOF'
ARG PHP_VERSION=8.3.21
FROM php:${PHP_VERSION}-apache-bookworm

RUN apt-get update && apt-get install -y \
    curl \
    default-mysql-client \
    less \
    git \
    unzip \
    libzip-dev \
    nano \
  && docker-php-ext-install mysqli pdo_mysql zip \
  && a2enmod rewrite \
  && pecl install xdebug \
  && rm -rf /var/lib/apt/lists/*

COPY init-wordpress.sh /usr/local/bin/init-wordpress.sh
RUN chmod +x /usr/local/bin/init-wordpress.sh

WORKDIR /var/www/html

CMD ["bash", "-lc", "init-wordpress.sh && apache2-foreground"]
EOF

cat > "${PROJECT_ROOT}/docker/php/init-wordpress.sh" <<'EOF'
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
EOF

cat > "${PROJECT_ROOT}/.devcontainer/devcontainer.json" <<'EOF'
{
  "name": "wp-devcontainer",
  "dockerComposeFile": "../docker-compose.yml",
  "service": "app",
  "workspaceFolder": "/var/www/html",
  "shutdownAction": "stopCompose",
  "customizations": {
    "vscode": {
      "extensions": [
        "bmewburn.vscode-intelephense-client",
        "xdebug.php-debug",
        "wordpresstoolbox.wordpress-toolbox",
        "eamodio.gitlens",
        "EditorConfig.EditorConfig"
      ],
      "settings": {
        "php.validate.executablePath": "/usr/local/bin/php"
      }
    }
  },
  "remoteUser": "root"
}
EOF

cat > "${PROJECT_ROOT}/README.md" <<'EOF'
# WordPress Dev Container Template

Docker Compose と Dev Container を使った WordPress 開発テンプレートです。

## 概要

このテンプレートは以下を前提にしています。

- PHP / DB / WordPress のバージョンを `.env` で切り替え可能
- Dev Container で VS Code からそのまま開発可能
- WordPress 日本語版を初回起動時に取得
- phpMyAdmin を同時起動
- Mailpit を同時起動
- `wp-content/uploads` を永続化
- DB は `mariadb` / `mysql` を `.env` で切り替え可能
- Xdebug は任意で有効化可能

## 想定バージョン初期値

- PHP 8.3.21
- WordPress 日本語版 6.9.4
- MariaDB 10.5.25

## ディレクトリ構成

```text
.
├─ .devcontainer/
├─ docker/
│  └─ php/
├─ src/
├─ .env.example
├─ docker-compose.yml
└─ README.md
````

## 初回セットアップ

`.env.example` をコピーして `.env` を作成します。

```bash
cp .env.example .env
```

起動します。

```bash
docker compose up --build -d
```

## アクセス先

* WordPress: `http://localhost:8080`
* phpMyAdmin: `http://localhost:8081`
* Mailpit UI: `http://localhost:8025`

## 停止

```bash
docker compose stop
```

## 再起動

```bash
docker compose up -d
```

## 停止して削除

```bash
docker compose down
```

## 停止して削除（volumeも削除）

```bash
docker compose down -v
```

## ビルドし直して起動

```bash
docker compose up --build -d
```

## DBエンジンの切り替え

`.env` で以下を変更してください。

MariaDB の場合:

```env
DB_IMAGE=mariadb
DB_VERSION=10.5.25
```

MySQL の場合:

```env
DB_IMAGE=mysql
DB_VERSION=8.4
```

DBエンジンを変更した場合、必要に応じて volume も削除してください。

```bash
docker compose down -v
```

## uploads 永続化

`wp-content/uploads` は Docker volume で永続化されています。
`docker compose down -v` を実行しない限り保持されます。

## Dev Container

VS Code でこのリポジトリを開き、Dev Containers 拡張からコンテナで再オープンしてください。

## src の扱い

このテンプレート repo では `src/` は ignore 想定です。
各案件ではこのテンプレートを元に新しいリポジトリを作成し、`src/` 配下でテーマ・プラグイン・WordPress 実装を進めてください。

## Mailpit

ローカルでのメール確認用に Mailpit を同時起動します。

SMTP 設定例:

* Host: `mailpit`
* Port: `1025`
* Encryption: なし
* Authentication: なし

## Xdebug

このテンプレートでは Xdebug を任意で有効化できます。
通常開発では無効のままで問題ありません。

`.env` で有効化:

```env
XDEBUG_ENABLED=1
```

VS Code 側の待受ポートは `9003` を使用します。
EOF

cat > "${PROJECT_ROOT}/.gitignore" <<'EOF'
.env
src/*
!src/.gitkeep
EOF

touch "${PROJECT_ROOT}/src/.gitkeep"

chmod +x "${PROJECT_ROOT}/docker/php/init-wordpress.sh"

echo "Template generated in: ${PROJECT_ROOT}"
echo "Next steps:"
echo "  cp .env.example .env"
echo "  docker compose up --build -d"
