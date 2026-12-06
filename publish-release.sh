#!/usr/bin/env bash
# Upload the prebuilt binary as a GitHub Release asset.
# Usage: GITHUB_TOKEN=<token> bash publish-release.sh <tag> <path-to-binary>
#   e.g. GITHUB_TOKEN=ghp_xxx bash publish-release.sh v0.79.3-steamos ./inputplumber
set -e

TAG="${1:?usage: publish-release.sh <tag> <binary>}"
BIN="${2:?usage: publish-release.sh <tag> <binary>}"
REPO="${GITHUB_REPOSITORY:-WAYK-A/inputplumber-legion-go-fix}"
TOKEN="${GITHUB_TOKEN:?set GITHUB_TOKEN}"

[ -f "$BIN" ] || { echo "no such file: $BIN"; exit 1; }

echo "==> Creating release $TAG in $REPO"
RESP=$(curl -sS -X POST -H "Authorization: token $TOKEN" -H "Accept: application/vnd.github+json" \
  "https://api.github.com/repos/$REPO/releases" \
  -d "{\"tag_name\":\"$TAG\",\"name\":\"$TAG\",\"draft\":false,\"prerelease\":false,
       \"body\":\"Prebuilt patched InputPlumber for SteamOS 3.9.x on Lenovo Legion Go.\n\nVerify: see SHA256SUMS in the repo.\"}")
echo "$RESP" | grep -q '"upload_url"' || { echo "$RESP"; exit 1; }

UPLOAD_URL=$(echo "$RESP" | sed -n 's/.*"upload_url": *"\([^"]*\)".*/\1/p' | sed 's/{?name,label}//')
NAME="inputplumber-0.79.3-steamos-x86_64"

echo "==> Uploading $BIN as $NAME"
curl -sS -X POST -H "Authorization: token $TOKEN" -H "Content-Type: application/octet-stream" \
  --data-binary "@$BIN" "$UPLOAD_URL?name=$NAME" | grep -q '"state"' \
  && echo "Uploaded. Verify with: sha256sum $BIN" || { echo "upload failed"; exit 1; }

sha256sum "$BIN"
