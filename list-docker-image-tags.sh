#!/bin/bash
# list-docker-image-tags.sh - List tags for a Docker Hub image
# copied the code from here: https://oneuptime.com/blog/post/2026-02-08-how-to-search-for-docker-images-on-docker-hub-from-the-cli/view

IMAGE=$1
PAGE_SIZE=${2:-25}

if [ -z "$IMAGE" ]; then
  echo "Usage: $0 <image> [page_size]"
  echo "Example: $0 nginx 10"
  exit 1
fi

# Handle official images (no namespace) vs user images
if [[ "$IMAGE" == *"/"* ]]; then
  REPO="$IMAGE"
else
  REPO="library/$IMAGE"
fi

# Fetch and display tags
curl -s "https://hub.docker.com/v2/namespaces/${REPO%/*}/repositories/${REPO##*/}/tags?page_size=${PAGE_SIZE}&ordering=-last_updated" |
  python3 -c "
import json, sys
data = json.load(sys.stdin)
if 'results' not in data:
    print('Image not found or error occurred')
    sys.exit(1)
for tag in data['results']:
    size = tag.get('full_size', 0)
    size_mb = size / (1024*1024) if size else 0
    print(f\"{tag['name']:40s} {size_mb:8.1f} MB  Updated: {tag['last_updated'][:10]}\")
"
