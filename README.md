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
