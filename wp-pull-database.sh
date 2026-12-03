#!/bin/bash

set -Eeuo pipefail

###
# Pull Pantheon LIVE database to local Valet Multisite
# Example Site: su-edu.live
# Example Local: su.test
###

# SITE_ARG="$1"
# ENV_ARG="$2"

PANTHEON_SITE="${1:-su-edu}"
PANTHEON_ENV="${2:-live}"
SITE_ENV="${PANTHEON_SITE}.${PANTHEON_ENV}"
BACKUP_DIR="${BACKUP_DIR:-$HOME/Downloads/pantheon-db-backups}"
TIMESTAMP="$(date +%d%m%Y-%H%M%S)"

case "$PANTHEON_SITE" in
"su-edu")
  # Adjust this if your local repo path is different.
  LOCAL_WP_PATH="${LOCAL_WP_PATH:-$HOME/Sites/su}"
  LIVE_URL="${LIVE_URL:-https://www.su.edu}"
  LOCAL_URL="${3:-https://su.test}"
  ;;
"su-ssmtva")
  LOCAL_WP_PATH="${LOCAL_WP_PATH:-$HOME/Sites/ssmt}"
  LIVE_URL="${LIVE_URL:-https://www.ssmtva.org}"
  LOCAL_URL="${3:-https://ssmt.test}"
  ;;
"su-dev-network-environment")
  LOCAL_WP_PATH="${LOCAL_WP_PATH:-$HOME/Sites/su_dev}"
  LIVE_URL="${LIVE_URL:-https://live-su-dev-network-environment.pantheonsite.io}"
  LOCAL_URL="${3:-https://su-dev.test}"
  ;;
*)
  echo "Ce site n'existe pas"
  exit 3
  ;;
esac

case "$PANTHEON_SITE" in
"su-edu" | "su-ssmtva" | "su-dev-network-environment")
  echo "Populating live and local domains..."
  LIVE_DOMAIN="$(echo "${LIVE_URL}" | sed -E 's/^\s*.*:\/\///g')"
  LOCAL_DOMAIN="$(echo "${LOCAL_URL}" | sed -E 's/^\s*.*:\/\///g')"
  echo "Live domain: ${LIVE_DOMAIN}"
  echo "Local domain: ${LOCAL_DOMAIN}"
  ;;
*)
  echo "Ce site n'existe pas"
  exit 3
  ;;
esac

# this looks for any backup files that were already made during the current day
# got the solution here: https://stackoverflow.com/questions/801095/how-do-i-find-all-the-files-that-were-created-today-in-unix-linux
PANTHEON_DB_BACKUP_SAVED="$(find "$BACKUP_DIR" -name "*${PANTHEON_SITE}-${PANTHEON_ENV}*" -mtime -1 -type f -print)"
PANTHEON_DB_BACKUP="${BACKUP_DIR}/${PANTHEON_SITE}-${PANTHEON_ENV}-database-${TIMESTAMP}.sql.gz"
LOCAL_DB_BACKUP="${BACKUP_DIR}/local-before-${LOCAL_DOMAIN}-${TIMESTAMP}.sql"
CMD_OPTIONS=(--url="$LIVE_URL" --all-tables-with-prefix --precise --recurse-objects --report-changed-only)

[[ -d "$BACKUP_DIR" ]] || mkdir -p "$BACKUP_DIR"

echo ""
echo "Pantheon source: ${SITE_ENV}"
echo "Local WP path:   ${LOCAL_WP_PATH}"
echo "Live URL:        ${LIVE_URL}"
echo "Local URL:       ${LOCAL_URL}"
echo ""

command -v terminus > /dev/null 2>&1 || {
  echo "Error: terminus is not installed or not in PATH."
  exit 1
}

command -v wp > /dev/null 2>&1 || {
  echo "Error: wp-cli is not installed or not in PATH."
  exit 1
}

command -v gunzip > /dev/null 2>&1 || {
  echo "Error: gunzip is not installed or not in PATH."
  exit 1
}

if [[ ! -d "$LOCAL_WP_PATH" ]]; then
  echo "Error: LOCAL_WP_PATH does not exist: $LOCAL_WP_PATH"
  exit 1
fi

cd "$LOCAL_WP_PATH"

echo "Checking local WordPress install..."
wp core is-installed || {
  echo "Error: WP-CLI cannot find a valid WordPress install at ${LOCAL_WP_PATH}."
  exit 1
}

wp core is-installed --network && CMD_OPTIONS+=(--network)

echo ""
echo "This will:"
echo "1. Create a fresh database backup from ${SITE_ENV}"
echo "2. Download it locally"
echo "3. Export your current local DB as a safety backup"
echo "4. Reset your local DB"
echo "5. Import the live Pantheon DB"
echo "6. Replace $LIVE_DOMAIN with $LOCAL_DOMAIN network-wide"
echo ""

read -r -p "Type PULL-LIVE-DB to continue: " CONFIRM

if [[ "$CONFIRM" != "PULL-LIVE-DB" ]]; then
  echo "Aborted."
  exit 0
fi

echo "Value of saved pantheon file is: $PANTHEON_DB_BACKUP_SAVED"

if [[ ! -f "$PANTHEON_DB_BACKUP_SAVED" ]]; then
  echo ""
  echo "Creating fresh Pantheon LIVE database backup..."
  terminus backup:create "$SITE_ENV" --element=db --keep-for=7 --yes

  echo ""
  echo "Downloading latest Pantheon LIVE database backup..."
  terminus backup:get "$SITE_ENV" --element=db --to="$PANTHEON_DB_BACKUP"

  echo ""
  echo "Downloaded:"
  echo "$PANTHEON_DB_BACKUP"
else
  echo ""
  echo "A backup was already made today"
  echo "Proceeding to use that backup..."
fi

echo ""
echo "Exporting current local database before reset..."
wp db export "$LOCAL_DB_BACKUP"

echo ""
echo "Local DB safety backup saved to:"
echo "$LOCAL_DB_BACKUP"

echo ""
echo "Resetting local database..."
wp db reset --yes

echo ""
echo "Importing Pantheon LIVE database into local..."
if [[ -f "$PANTHEON_DB_BACKUP_SAVED" ]]; then
  gunzip -c "$PANTHEON_DB_BACKUP_SAVED" | wp db import -
else
  gunzip -c "$PANTHEON_DB_BACKUP" | wp db import -
fi

echo ""
echo "Running dry-run search/replace first..."
wp search-replace "$LIVE_URL" "$LOCAL_URL" "${CMD_OPTIONS[@]}" --dry-run
wp search-replace "http://${LIVE_DOMAIN}" "$LOCAL_URL" "${CMD_OPTIONS[@]}" --dry-run
wp search-replace "//${LIVE_DOMAIN}" "//${LOCAL_DOMAIN}" "${CMD_OPTIONS[@]}" --dry-run
wp search-replace "$LIVE_DOMAIN" "$LOCAL_DOMAIN" "${CMD_OPTIONS[@]}" --dry-run

echo ""
read -r -p "Dry-run complete. Type APPLY-REPLACE to run the actual replacements: " APPLY

if [[ "$APPLY" != "APPLY-REPLACE" ]]; then
  echo "Stopped after import and dry-run. Your local DB has live data but URLs were not replaced."
  exit 0
fi

echo ""
echo "Applying network-wide search/replace..."

wp search-replace "$LIVE_URL" "$LOCAL_URL" "${CMD_OPTIONS[@]}"
wp search-replace "http://${LIVE_DOMAIN}" "$LOCAL_URL" "${CMD_OPTIONS[@]}"
wp search-replace "//${LIVE_DOMAIN}" "//${LOCAL_DOMAIN}" "${CMD_OPTIONS[@]}"
wp search-replace "$LIVE_DOMAIN" "$LOCAL_DOMAIN" "${CMD_OPTIONS[@]}"

echo ""
echo "Flushing local object cache..."
wp cache flush || true

echo ""
echo "Verifying network URLs if multisite..."
wp core is-installed --network && {
  wp site list --fields=blog_id,url --format=table --url="$LOCAL_URL" || true
}

echo ""
echo "Checking for remaining $LIVE_DOMAIN references..."
wp search-replace "$LIVE_DOMAIN" "$LOCAL_DOMAIN" \
  --url="$LOCAL_URL" \
  --network \
  --all-tables-with-prefix \
  --report-changed-only \
  --dry-run || true

echo ""
echo "Done."
echo "Local database has been refreshed from ${SITE_ENV} and converted to ${LOCAL_URL}."
