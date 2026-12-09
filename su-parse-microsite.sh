#!/bin/bash

# verify that the site exists on the internet
if ! command -v http || ! command -v https || ! command -v httpie; then
  echo "http(s) and httpie are not downloaded..."
  echo "checking for curl"
  if ! command -v curl; then
    echo "curl is not downloaded..."
    echo "download httpie or curl and try again"
    exit 1
  else
    echo "will use curl as the alternative tool"
  fi
fi

if ! command -v httrack; then
  echo "httrack is not installed..."
  echo "download and try again..."
  exit 1
fi

# HTTP_CMD=$(https --headers www.su.edu | grep "200 OK")
# CURL_CMD=$(curl -I https://www.su.edu | grep "HTTP/2 200")

if ! HTTP_CMD=$(https --headers www.su.edu | grep "200 OK") || ! CURL_CMD=$(curl -I https://www.su.edu | grep "HTTP/2 200"); then
  echo "command failed"
  exit 1
elif [[ -z "$HTTP_CMD" ]] || [[ -z "$CURL_CMD" ]]; then
  echo "No headers captured"
  exit 1
else
  echo "headers captured"
  printf '%s\n' "$HTTP_CMD" || printf '%s\n' "$CURL_CMD"
fi

if httrack "https://www.su.edu/homepage/alt-homepage" \
  "https://www.su.edu/homepage/alt-homepage/aos" \
  "https://www.su.edu/homepage/alt-homepage/emergency-updates" \
  --index 0 \
  --structure 1004 \
  --path "$HOME/web_development/su/micro_httrack" \
  "+*.jpg" \
  "+*.jpeg" \
  "+*.png" \
  "+*.webp" \
  "+*.svg" \
  "+*.gif" \
  "+*.css" \
  "+*.js"; then
  echo "parsing and processing of webpages successful"
  echo "proceeding with file transfer..."
  sleep 2s
else
  echo "parsing and processing failed"
  exit 1
fi

if rsync --archive --verbose --delete --checksum "$HOME/web_development/su/micro_httrack/" "$HOME/Sites/su/docs"; then
  echo "file transfer successful"
  echo "some changes may be need to be pushed by git..."
  echo "running git status..."
  git -C "$HOME/Sites/su" status
else
  echo "file transfer failed"
  echo "Running git status..."
  echo "consider executing a git reset if cleanup is required"
  exit 1
fi

echo "accessing the docs directory in the su repo..."
cd "$HOME/Sites/su/docs" || exit 1

# removing files not needed & appropriately renaming files post-transfer

rm gtm*.html
rm index-5.html
[[ ! -f $HOME/Sites/su/docs/index.html ]] && mv "$HOME/Sites/su/docs/index-2.html" "$HOME/Sites/su/docs/index.html"
[[ ! -f $HOME/Sites/su/docs/aos.html ]] && mv "$HOME/Sites/su/docs/index-3.html" "$HOME/Sites/su/docs/aos.html"
[[ ! -f $HOME/Sites/su/docs/emergency.html ]] && mv "$HOME/Sites/su/docs/index-4.html" "$HOME/Sites/su/docs/emergency.html"

# changing the link for the header logo on each page
find "$HOME/Sites/su/docs" -type f -name "*.html" -exec bash -c '
  for current_file do
    echo "Giving the header the correct link for $current_file"

    sed -i "" "/https:\/\/www\.su\.edu/ {
      /wp-block-site-logo/ s#https://www.su.edu/#./#
    }" "$current_file"
  done' _ {} +

find "$HOME/Sites/su/docs" -type f -name "*.html" -exec sed -i "" "s/index-2.html/index.html/g; s/index-3.html/aos.html/g; s/index-4.html/emergency.html/g;" {} +

sed -i "" "/Explore/ {
  /wp-element-button/ s#index-5.html#aos#
}" "$HOME/Sites/su/docs/index.html"

# httrack "https:// ww.su.edu/homepage/alt-homepage" \
#   "https://www.su.edu/homepage/alt-homepage/aos" \
#   "https://www.su.edu/homepage/alt-homepage/emergency-updates/" \
#   --index 0 \
#   --user-structure "%n%q.%t" \
#   --path "$HOME/web_development/su/micro_httrack" \
#   "+*.jpg" \
#   "+*.jpeg" \
#   "+*.png" \
#   "+*.webp" \
#   "+*.svg" \
#   "+*.gif" \
#   "+*.css" \
#   "+*.js"
