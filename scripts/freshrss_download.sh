#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="${SCRIPT_DIR}/.env"

if [[ -f "$ENV_FILE" ]]; then
  set -a
  source "$ENV_FILE"
  set +a
else
  echo "Missing .env file at: $ENV_FILE" >&2
  exit 1
fi

: "${FRESHRSS_URL:?Missing FRESHRSS_URL in .env}"
: "${FRESHRSS_USER:?Missing FRESHRSS_USER in .env}"
: "${FRESHRSS_API_PASS:?Missing FRESHRSS_API_PASS in .env}"
: "${DOWNLOAD_DIR:?Missing DOWNLOAD_DIR in .env}"

ARCHIVE_FILE="${ARCHIVE_FILE:-${DOWNLOAD_DIR}/downloaded_videos.txt}"

mkdir -p "$DOWNLOAD_DIR" "$(dirname -- "$ARCHIVE_FILE")"

# Fever API expects md5("username:api_password")
API_KEY=$(printf '%s:%s' "$FRESHRSS_USER" "$FRESHRSS_API_PASS" | md5sum | awk '{print $1}')

SAVED_IDS=$(curl -fsSL -X POST \
  -d "api_key=${API_KEY}" \
  "${FRESHRSS_URL}?api&saved_item_ids" \
  | jq -r 'select(.auth == 1) | .saved_item_ids // empty')

if [[ -z "$SAVED_IDS" ]]; then
  echo "No starred items found (or auth failed)."
  exit 0
fi

RESPONSE=$(curl -fsSL -X POST \
  -d "api_key=${API_KEY}" \
  --data-urlencode "with_ids=${SAVED_IDS}" \
  "${FRESHRSS_URL}?api&items")

AUTH_OK=$(printf '%s' "$RESPONSE" | jq -r '.auth // 0')
if [[ "$AUTH_OK" != "1" ]]; then
  echo "FreshRSS Fever API authentication failed." >&2
  exit 1
fi

URLS=()
mapfile -t URLS < <(
  printf '%s' "$RESPONSE" | jq -r '
    .items[]?
    | select(.is_saved == 1)
    | .url // empty
  ' \
  | grep -Eo 'https?://((www\.|m\.)?(youtube\.com/(watch\?[^"'\''[:space:]<>]+|shorts/[^"'\''[:space:]<>/?#&]+|embed/[^"'\''[:space:]<>/?#&]+|v/[^"'\''[:space:]<>/?#&]+)|youtu\.be/[^"'\''[:space:]<>/?#&]+)|invidious\.[^/"'\''[:space:]<>]+/(watch\?[^"'\''[:space:]<>]+|v/[^"'\''[:space:]<>/?#&]+))' \
  | sed -E 's/&/\&/g; s/[.,;)]+$//' \
  | sort -u
)

echo "Found ${#URLS[@]} unique video URL(s) in starred items:"
if [[ "${#URLS[@]}" -gt 0 ]]; then
  printf '  %s\n' "${URLS[@]}"
else
  echo "No new YouTube URLs to process."
  exit 0
fi

for url in "${URLS[@]}"; do
  echo "Processing: $url"
  if ! yt-dlp \
    --no-playlist \
    -f "bv*[height<=1080]+ba/b[height<=1080]/bv*+ba/b" \
    --merge-output-format mp4 \
    --download-archive "$ARCHIVE_FILE" \
    -P "$DOWNLOAD_DIR" \
    "$url"; then
    echo "Warning: failed to download $url, continuing..." >&2
  fi
done
