#!/usr/bin/env bash
# Build the release archive of the vsm.restadmin module.
#
# Usage:
#   scripts/build-release.sh [out_dir]      build <out_dir>/vsm.restadmin-<VERSION>.zip (default: dist)
#   scripts/build-release.sh --print-version  print the module VERSION and exit
#
# The archive has one root folder, vsm.restadmin/. It holds tracked files of
# HEAD only, without tests/. The last line of output is the archive path.
set -euo pipefail

MODULE_ID="vsm.restadmin"
MODULE_DIR="local/modules/${MODULE_ID}"
VERSION_FILE="${MODULE_DIR}/install/version.php"

cd "$(git rev-parse --show-toplevel)"

# Read VERSION from HEAD, so the archive and the version come from one commit.
read_version() {
  local version
  version=$(git show "HEAD:${VERSION_FILE}" \
    | grep "'VERSION'" | grep -v 'VERSION_DATE' \
    | sed -E "s/.*'VERSION'[[:space:]]*=>[[:space:]]*'([^']*)'.*/\1/")
  if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "error: VERSION in ${VERSION_FILE} is empty or not X.Y.Z: '${version}'" >&2
    return 1
  fi
  echo "$version"
}

if [[ "${1:-}" == "--print-version" ]]; then
  read_version
  exit 0
fi

OUT_DIR="${1:-dist}"
VERSION=$(read_version)
ZIP="${OUT_DIR}/${MODULE_ID}-${VERSION}.zip"

mkdir -p "$OUT_DIR"
rm -f "$ZIP"

# Archive the module tree of HEAD. The pathspec drops tests/.
# autocrlf=false keeps blob bytes (LF) unchanged.
git -c core.autocrlf=false archive --format=zip --prefix="${MODULE_ID}/" \
  -o "$ZIP" "HEAD:${MODULE_DIR}" -- ':(exclude)tests'

echo "$ZIP"
