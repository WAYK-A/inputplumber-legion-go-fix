#!/usr/bin/env bash
# Upload the release zip (everything in one archive) as a GitHub Release asset.
# Usage: GITHUB_TOKEN=<token> bash publish-release.sh <tag> <path-to-zip>
#   e.g. GITHUB_TOKEN=ghp_xxx bash publish-release.sh v0.79.3-steamos \
#          ./legion-go-gyro-fix-steamos-v0.79.3.zip
set -e

TAG="${1:?usage: publish-release.sh <tag> <zip>}"
ZIP="${2:?usage: publish-release.sh <tag> <zip>}"
REPO="${GITHUB_REPOSITORY:-WAYK-A/inputplumber-legion-go-fix}"
TOKEN="${GITHUB_TOKEN:?set GITHUB_TOKEN}"

[ -f "$ZIP" ] || { echo "no such file: $ZIP"; exit 1; }

ZIP_SHA=$(sha256sum "$ZIP" | cut -d' ' -f1)
BASE=$(basename "$ZIP")

echo "==> Creating release $TAG in $REPO"
RESP=$(curl -sS -X POST -H "Authorization: token $TOKEN" -H "Accept: application/vnd.github+json" \
  "https://api.github.com/repos/$REPO/releases" \
  -d "{\"tag_name\":\"$TAG\",\"name\":\"$TAG\",\"draft\":false,\"prerelease\":false,
       \"body\":\"All-in-one archive for SteamOS 3.9.x on Lenovo Legion Go: patched inputplumber + installer + configs + test tools.\\n\\nInstall: unzip, then \`bash install-steamos.sh\`.\\n\\nSHA256 of this archive: $ZIP_SHA\\nBinary checksum: see SHA256SUMS in the repo.\"}")
echo "$RESP" | grep -q '"upload_url"' || { echo "$RESP"; exit 1; }

UPLOAD_URL=$(echo "$RESP" | sed -n 's/.*"upload_url": *"\([^"]*\)".*/\1/p' | sed 's/{?name,label}//')

echo "==> Uploading $ZIP as $BASE"
curl -sS -X POST -H "Authorization: token $TOKEN" -H "Content-Type: application/octet-stream" \
  --data-binary "@$ZIP" "$UPLOAD_URL?name=$BASE" | grep -q '"state"' \
  && echo "Uploaded." || { echo "upload failed"; exit 1; }

echo ""
echo "Release ready. In the release notes the archive SHA256 is:"
echo "  $ZIP_SHA"
sha256sum "$ZIP"
