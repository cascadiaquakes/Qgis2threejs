#!/bin/bash

# local_build.sh - Build a clean Qgis2threejs.zip from the working directory
# This script must be run from the root of the repo.

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(dirname "$SCRIPT_DIR")"
PLUGINNAME=Qgis2threejs
ZIPNAME=${PLUGINNAME}.zip
STAGING_DIR="$(mktemp -d)"

cleanup() {
  rm -rf "${STAGING_DIR}"
}
trap cleanup EXIT

cd "$REPO_ROOT"

echo "${PLUGINNAME} local build started from: $REPO_ROOT"

# esbuild requires Node.js 18 or newer. Check this before npm emits a less
# helpful ES-module syntax error when an older system Node.js is installed.
if ! command -v node >/dev/null 2>&1; then
  echo "Error: Node.js is not installed. Install Node.js 18 or newer."
  exit 1
fi

NODE_MAJOR="$(node -p 'Number(process.versions.node.split(".")[0])')"
if [ "${NODE_MAJOR}" -lt 18 ]; then
  echo "Error: Node.js 18 or newer is required (found $(node --version))."
  echo "Upgrade Node.js in this environment, reinstall dependencies, and retry."
  exit 1
fi

# Clean up
echo "Removing old zip and pyc files"
rm -f "${ZIPNAME}"
find . -name "*.pyc" -delete

# Prompt user
echo "[Check] web viewer source updated?"
echo "[Check] PLUGIN_VERSION and PLUGIN_VERSION_INT in conf.py updated?"
echo -n "[Check] metadata.txt version updated? [y/n]... "
read ret
if [ "${ret}" != "y" ]; then
  echo "Aborting build"
  exit 1
fi

# Ensure DEBUG_MODE is off
echo "Setting DEBUG_MODE = 0 in conf.py"
sed -i 's/DEBUG_MODE = ./DEBUG_MODE = 0/' conf.py

# Build the TypeScript viewer. The generated web/js/dist directory is ignored by
# Git, so it must be built and added to the package explicitly.
echo "Building web viewer"
npm run build

# Copy the current versions of tracked files instead of archiving HEAD. This
# ensures that local, uncommitted edits (for example metadata.txt) are included.
echo "Staging current working tree"
mkdir -p "${STAGING_DIR}/${PLUGINNAME}"
git ls-files -z | tar --null --files-from=- -cf - | tar -xf - -C "${STAGING_DIR}/${PLUGINNAME}"

mkdir -p "${STAGING_DIR}/${PLUGINNAME}/web/js"
cp -R web/js/dist "${STAGING_DIR}/${PLUGINNAME}/web/js/"

echo "Creating ${ZIPNAME} from current tracked files"
if command -v zip >/dev/null 2>&1; then
  (cd "${STAGING_DIR}" && zip -qr "${REPO_ROOT}/${ZIPNAME}" "${PLUGINNAME}")
elif command -v powershell.exe >/dev/null 2>&1 && command -v cygpath >/dev/null 2>&1; then
  # Git Bash for Windows does not include zip by default.
  STAGED_PLUGIN_WIN="$(cygpath -w "${STAGING_DIR}/${PLUGINNAME}")"
  ZIP_PATH_WIN="$(cygpath -w "${REPO_ROOT}/${ZIPNAME}")"
  powershell.exe -NoProfile -NonInteractive -Command \
    "Compress-Archive -LiteralPath '${STAGED_PLUGIN_WIN}' -DestinationPath '${ZIP_PATH_WIN}' -Force"
else
  echo "Error: neither zip nor Windows PowerShell Compress-Archive is available."
  exit 1
fi

echo "Created ${ZIPNAME}"
ls -lh "${ZIPNAME}"
