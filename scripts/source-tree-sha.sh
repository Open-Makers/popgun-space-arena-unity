#!/bin/bash
# Compute a deterministic SHA-256 over tracked Unity project sources + pinned SDK version.
# Excludes version files (StreamingAssets/version.txt, bundleVersion line) so tagging never invalidates the cache.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

CHECK_CLEAN=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --check-clean) CHECK_CLEAN=1; shift ;;
    -h|--help)
      printf 'Usage: %s [--check-clean]\n' "${0##*/}" >&2
      exit 0
      ;;
    *)
      printf 'error: unknown argument: %s\n' "$1" >&2
      exit 2
      ;;
  esac
done

INCLUDE_PATHS=(
  "Assets"
  "Packages/manifest.json"
  "Packages/packages-lock.json"
  "ProjectSettings"
  ".popgun-sdk-version"
)

if [[ "${CHECK_CLEAN}" -eq 1 ]]; then
  dirty="$(git -C "${REPO_ROOT}" status --porcelain -- "${INCLUDE_PATHS[@]}")"
  if [[ -n "${dirty}" ]]; then
    printf 'error: tracked Unity inputs have uncommitted changes:\n%s\n' "${dirty}" >&2
    exit 1
  fi
fi

python3 - "${REPO_ROOT}" <<'PY'
import hashlib
import os
import re
import subprocess
import sys

root = sys.argv[1]
include_paths = [
    "Assets",
    "Packages/manifest.json",
    "Packages/packages-lock.json",
    "ProjectSettings",
    ".popgun-sdk-version",
]
exclude_rel = {
    "Assets/StreamingAssets/version.txt",
}

out = subprocess.check_output(
    ["git", "-C", root, "ls-files", "-z", "--", *include_paths]
)
rels = sorted(
    r for r in (p.decode("utf-8") for p in out.split(b"\0") if p)
    if r not in exclude_rel
)
if not rels:
    raise SystemExit("error: no tracked Unity source files found to hash")

h = hashlib.sha256()
for rel in rels:
    fpath = os.path.join(root, rel)
    h.update(rel.encode("utf-8"))
    h.update(b"\0")
    with open(fpath, "rb") as fh:
        data = fh.read()
    if rel == "ProjectSettings/ProjectSettings.asset":
        data = re.sub(rb"(?m)^[ \t]*bundleVersion:.*\r?\n?", b"", data)
    h.update(data)
    h.update(b"\0")

print(h.hexdigest())
PY
