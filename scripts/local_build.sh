#!/bin/bash

# local_build.sh - Build a clean Qgis2threejs.zip from the working directory
# This script must be run from the root of the repo.

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(dirname "$SCRIPT_DIR")"
PLUGINNAME=Qgis2threejs
ZIPNAME=${PLUGINNAME}.zip

cd "$REPO_ROOT"

echo "${PLUGINNAME} local build started from: $REPO_ROOT"

# Clean up
echo "Removing old zip and pyc files"
rm -f "${ZIPNAME}"
find . -name "*.pyc" -delete

# Prompt user
echo "[Check] js/Qgis2threejs.js version updated?"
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

# Create zip using git archive
echo "Creating ${ZIPNAME} using git archive"
git archive --prefix="${PLUGINNAME}/" -o "${ZIPNAME}" HEAD

echo "Created ${ZIPNAME}"
ls -lh "${ZIPNAME}"