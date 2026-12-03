#!/bin/bash

# this simple bash script serves to push the su-map tiles to the pantheon server
# this script is not fully optimal. i need to add some more things
# todo: automagically pull killian's changes from git if needed
# rename the directory, after pulling, and adjust it's location (~/web_development/su/map)
# add a testing (--dry-run) feature
# add error handling (check for existent of map directory under su/web_development, rsync, rsyncy, etc)

SITE="${1:-su-edu}"
ENVIRONMENT="${2:-live}"
PANTHEON_SERVER_USERNAME="$(terminus connection:info "$SITE"."$ENVIRONMENT" --fields=sftp_username --format=string)"
PANTHEON_SERVER_HOST="$(terminus connection:info "$SITE"."$ENVIRONMENT" --fields=sftp_host --format=string)"
# shellcheck disable=SC2088
PANTHEON_SERVER_TEMP_DIR="~/tmp"
PANTHEON_SERVER_PATH="files/su-map-assets"
PANTHEON_REMOTE_SHELL_CMD="ssh -p 2222"

SRC="$HOME/web_development/su/map/assets/tiles-v7"
DEST="$PANTHEON_SERVER_USERNAME@$PANTHEON_SERVER_HOST:$PANTHEON_SERVER_PATH"

RUN_COMMAND=$(which rsyncy || which rsync)
RSYNC_OPTIONS=(--archive --verbose --copy-links --delete --size-only --checksum --ipv4 --progress --temp-dir="$PANTHEON_SERVER_TEMP_DIR" --rsh="$PANTHEON_REMOTE_SHELL_CMD")

"$RUN_COMMAND" "${RSYNC_OPTIONS[@]}" "$SRC" "$DEST"
