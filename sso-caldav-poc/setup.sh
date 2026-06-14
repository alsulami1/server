#!/usr/bin/env bash
# End-to-end setup that was used to prove CalDAV-over-Bearer on Nextcloud 34
# running from this source tree, with a mock OIDC issuer in place of Keycloak.
#
# Run from the Nextcloud server root (the parent of this directory).
# Requires: php (cli, with openssl/pdo_sqlite/...), composer, git, openssl, curl.
set -euo pipefail
NC_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
POC="$NC_ROOT/sso-caldav-poc"
DATA=/home/user/nc-data
cd "$NC_ROOT"

echo "== 1. vendored PHP deps (3rdparty submodule) =="
[ -f 3rdparty/autoload.php ] || git submodule update --init --depth 1 3rdparty

echo "== 2. install Nextcloud (SQLite) =="
if ! php occ status 2>/dev/null | grep -q 'installed: true'; then
  php occ maintenance:install --database=sqlite \
    --admin-user=admin --admin-pass='Admin12345!' --data-dir="$DATA"
fi
php occ config:system:set trusted_domains 1 --value=127.0.0.1:8080
php occ config:system:set overwrite.cli.url --value=http://127.0.0.1:8080
php occ config:system:set allow_local_remote_servers --value=true --type=boolean
OC_PASS='Alice12345!' php occ user:add --password-from-env --display-name='Alice Example' alice || true

echo "== 3. install + build user_oidc (clone, composer, mozart scope, compat patch) =="
if [ ! -d apps/user_oidc ]; then
  git clone --depth 1 https://github.com/nextcloud/user_oidc.git apps/user_oidc
fi
( cd apps/user_oidc
  git apply "$POC/patches/0001-user_oidc-guard-registerAlternativeLoginProvider.patch" 2>/dev/null || true
  COMPOSER_ALLOW_SUPERUSER=1 composer install --no-plugins --no-scripts --no-dev -q
  if [ ! -f lib/Vendor/Firebase/JWT/JWT.php ]; then
    mkdir -p /tmp/mz
    COMPOSER_ALLOW_SUPERUSER=1 composer require coenjacobs/mozart:^0.7.1 --working-dir=/tmp/mz --no-plugins -q
    COMPOSER_ALLOW_SUPERUSER=1 php /tmp/mz/vendor/bin/mozart compose
  fi )
php occ app:enable user_oidc

echo "== 4. mock OIDC issuer (RS256 JWKS + discovery) on :9000 =="
mkdir -p /tmp/oidc
[ -f /tmp/oidc/priv.pem ] || { openssl genrsa -out /tmp/oidc/priv.pem 2048; openssl rsa -in /tmp/oidc/priv.pem -pubout -out /tmp/oidc/pub.pem; }
cp "$POC"/mock-oidc/*.php /tmp/oidc/
php /tmp/oidc/make-setup.php
pkill -f '127.0.0.1:9000' 2>/dev/null || true
nohup php -S 127.0.0.1:9000 /tmp/oidc/router.php >/tmp/oidc-server.log 2>&1 &

echo "== 5. register user_oidc provider with Bearer checking =="
php occ user_oidc:provider keycloak -c nextcloud-client -s dummysecret \
  -d http://127.0.0.1:9000/.well-known/openid-configuration \
  --check-bearer=1 --bearer-provisioning=1 --unique-uid=0 --mapping-uid=sub

echo "== 6. start Nextcloud on :8080 =="
pkill -f 'S 127.0.0.1:8080' 2>/dev/null || true
nohup php -d memory_limit=512M -S 127.0.0.1:8080 -t "$NC_ROOT" "$POC/nc-builtin-router.php" >/tmp/nc-server.log 2>&1 &
sleep 3
echo "== done. run: bash $POC/test-matrix.sh =="
