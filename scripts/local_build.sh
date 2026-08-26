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
echo "Removing old zip"
rm -f "${ZIPNAME}"

# Prompt user
echo "[Check] web viewer source updated?"
echo "[Check] PLUGIN_VERSION and PLUGIN_VERSION_INT in conf.py updated?"
echo -n "[Check] metadata.txt version updated? [y/n]... "
read ret
if [ "${ret}" != "y" ]; then
  echo "Aborting build"
  exit 1
fi

# Build the TypeScript viewer. The generated web/js/dist directory is ignored by
# Git, so it must be built and added to the package explicitly.
echo "Building web viewer"
npm run build

# Copy the current working tree without requiring a Git checkout. Python is a
# plugin development prerequisite and gives us the same behavior on macOS and
# Linux without relying on platform-specific sed or tar options.
echo "Staging current working tree"
python3 - "${REPO_ROOT}" "${STAGING_DIR}/${PLUGINNAME}" "${ZIPNAME}" <<'PY'
import shutil
import sys
from pathlib import Path

source = Path(sys.argv[1])
target = Path(sys.argv[2])
zipname = sys.argv[3]
ignored_dirs = {
    ".git", ".idea", ".venv", ".venv-pyqt5", ".venv-pyqt6", ".vscode",
    ".env", ".env-pyqt5", ".env-pyqt6", "node_modules", "__pycache__",
}

def ignore(directory, names):
    directory = Path(directory)
    ignored = set()
    for name in names:
        path = directory / name
        if name in ignored_dirs or path == source / zipname:
            ignored.add(name)
        elif name.endswith((".pyc", ".pyo", ".log", ".zip")):
            ignored.add(name)
    return ignored

shutil.copytree(source, target, ignore=ignore)

conf = target / "conf.py"
text = conf.read_text(encoding="utf-8")
lines = ["DEBUG_MODE = 0" if line.startswith("DEBUG_MODE = ") else line
         for line in text.splitlines()]
conf.write_text("\n".join(lines) + "\n", encoding="utf-8")
PY

echo "Creating ${ZIPNAME} from current working tree"
(cd "${STAGING_DIR}" && zip -qr "${REPO_ROOT}/${ZIPNAME}" "${PLUGINNAME}")

echo "Created ${ZIPNAME}"
ls -lh "${ZIPNAME}"
