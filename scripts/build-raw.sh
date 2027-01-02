#!/bin/bash
# Build raw Unity 6 standalone players (macOS Universal, Windows x64, Linux x64 via Mono)
# on macOS, upload zips to this repo's `build-cache` prerelease, and write `build-cache.json`.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

CACHE_TAG="build-cache"
REPO_SLUG="Open-Makers/popgun-space-arena-unity"
ARTIFACT_PREFIX="popgun-arena-unity"
UPLOAD_CACHE=1
UNITY_BIN="${UNITY_BIN:-}"

usage() {
  cat <<'EOF'
Usage: ./scripts/build-raw.sh [options]
  --no-upload         Build raw zips locally without uploading to GitHub or updating build-cache.json
  --unity <path>      Explicit path to Unity editor binary
  --repo <owner/repo> Override GitHub repository (default: Open-Makers/popgun-space-arena-unity)
  -h, --help          Show this help
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-upload) UPLOAD_CACHE=0; shift ;;
    --unity) UNITY_BIN="$2"; shift 2 ;;
    --repo) REPO_SLUG="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) printf 'error: unknown option: %s\n' "$1" >&2; usage >&2; exit 1 ;;
  esac
done

find_unity() {
  if [[ -n "${UNITY_BIN}" ]]; then
    if [[ ! -x "${UNITY_BIN}" ]]; then
      printf 'error: UNITY_BIN is not executable: %s\n' "${UNITY_BIN}" >&2
      exit 1
    fi
    printf '%s\n' "${UNITY_BIN}"
    return
  fi

  local candidates=(
    "/Applications/Unity/Hub/Editor/6000.7.1f1-arm64/Unity.app/Contents/MacOS/Unity"
    "/Applications/Unity/Hub/Editor/6000.7.1f1/Unity.app/Contents/MacOS/Unity"
  )
  local c
  for c in "${candidates[@]}"; do
    if [[ -x "$c" ]]; then
      printf '%s\n' "$c"
      return
    fi
  done

  # Fallback: newest 6000.* installed in Unity Hub
  local found=""
  found="$(find /Applications/Unity/Hub/Editor -maxdepth 4 -path '*/6000.*/Unity.app/Contents/MacOS/Unity' -type f 2>/dev/null | sort -r | head -n 1 || true)"
  if [[ -n "${found}" && -x "${found}" ]]; then
    printf '%s\n' "${found}"
    return
  fi

  printf 'error: Unity 6000.x editor not found; pass --unity <path> or set UNITY_BIN\n' >&2
  exit 1
}

sha256_file() {
  shasum -a 256 "$1" | awk '{print $1}'
}

UNITY_BIN="$(find_unity)"
printf 'Using Unity: %s\n' "${UNITY_BIN}"

# Verify Windows and Linux Mono playback engines are installed alongside macOS
UNITY_EDITOR_DIR="$(cd "$(dirname "${UNITY_BIN}")/../../.." && pwd)"
for engine in MacStandaloneSupport WindowsStandaloneSupport LinuxStandaloneSupport; do
  if [[ ! -d "${UNITY_EDITOR_DIR}/PlaybackEngines/${engine}" ]]; then
    printf 'error: missing Unity PlaybackEngine %s under %s/PlaybackEngines\n' "${engine}" "${UNITY_EDITOR_DIR}" >&2
    exit 1
  fi
done

"${REPO_ROOT}/scripts/install-sdk.sh"

TREE_SHA="$("${REPO_ROOT}/scripts/source-tree-sha.sh" --check-clean)"
printf 'Source tree SHA-256: %s\n' "${TREE_SHA}"

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "${WORK_DIR}"' EXIT

STAGE_MAC="${WORK_DIR}/stage-macos"
STAGE_WIN="${WORK_DIR}/stage-windows"
STAGE_LINUX="${WORK_DIR}/stage-linux"
OUT_DIR="${WORK_DIR}/out"
mkdir -p "${STAGE_MAC}" "${STAGE_WIN}" "${STAGE_LINUX}" "${OUT_DIR}"

run_unity_build() {
  local method="$1"
  local output_path="$2"
  local log_file="$3"
  printf 'Building %s -> %s\n' "${method}" "${output_path}"
  if ! "${UNITY_BIN}" \
    -batchmode \
    -nographics \
    -quit \
    -projectPath "${REPO_ROOT}" \
    -executeMethod "Popgun.SpaceArena.Editor.SpaceArenaBuilder.${method}" \
    -buildOutput "${output_path}" \
    -logFile "${log_file}"; then
    printf 'error: Unity build failed for %s (tail of %s):\n' "${method}" "${log_file}" >&2
    tail -n 60 "${log_file}" >&2 || true
    exit 1
  fi
}

run_unity_build "BuildMacOS" "${STAGE_MAC}/PopGun Arena Unity.app" "${WORK_DIR}/unity-macos.log"
run_unity_build "BuildWindows64" "${STAGE_WIN}/PopGun Arena Unity.exe" "${WORK_DIR}/unity-windows.log"
run_unity_build "BuildLinux64" "${STAGE_LINUX}/popgun-arena-unity" "${WORK_DIR}/unity-linux.log"

POST_TREE_SHA="$("${REPO_ROOT}/scripts/source-tree-sha.sh" --check-clean)"
if [[ "${POST_TREE_SHA}" != "${TREE_SHA}" ]]; then
  printf 'error: Unity build mutated tracked inputs (before=%s after=%s)\n' "${TREE_SHA}" "${POST_TREE_SHA}" >&2
  exit 1
fi

# Stamp source tree SHA into each build
printf '%s\n' "${TREE_SHA}" > "${STAGE_MAC}/PopGun Arena Unity.app/Contents/Resources/.popgun-source-tree-sha"
printf '%s\n' "${TREE_SHA}" > "${STAGE_WIN}/.popgun-source-tree-sha"
printf '%s\n' "${TREE_SHA}" > "${STAGE_LINUX}/.popgun-source-tree-sha"

MAC_ZIP="${OUT_DIR}/${ARTIFACT_PREFIX}-raw-macos.zip"
WIN_ZIP="${OUT_DIR}/${ARTIFACT_PREFIX}-raw-windows.zip"
LINUX_ZIP="${OUT_DIR}/${ARTIFACT_PREFIX}-raw-linux.zip"

ditto -c -k --sequesterRsrc --keepParent "${STAGE_MAC}/PopGun Arena Unity.app" "${MAC_ZIP}"
(cd "${STAGE_WIN}" && zip -qry "${WIN_ZIP}" .)
(cd "${STAGE_LINUX}" && zip -qry "${LINUX_ZIP}" .)

MAC_SHA="$(sha256_file "${MAC_ZIP}")"
WIN_SHA="$(sha256_file "${WIN_ZIP}")"
LINUX_SHA="$(sha256_file "${LINUX_ZIP}")"

printf 'Raw archives built:\n  macos:   %s\n  windows: %s\n  linux:   %s\n' "${MAC_SHA}" "${WIN_SHA}" "${LINUX_SHA}"

if [[ "${UPLOAD_CACHE}" -eq 0 ]]; then
  printf 'Skipping upload (--no-upload).\n'
  exit 0
fi

command -v gh >/dev/null 2>&1 || { printf 'error: gh CLI not found\n' >&2; exit 1; }

if ! gh release view "${CACHE_TAG}" --repo "${REPO_SLUG}" >/dev/null 2>&1; then
  gh release create "${CACHE_TAG}" \
    --repo "${REPO_SLUG}" \
    --prerelease \
    --title "Build Cache (internal raw builds)" \
    --notes "Raw Unity standalone players built on macOS and consumed by .github/workflows/release.yml."
fi

gh release upload "${CACHE_TAG}" \
  --repo "${REPO_SLUG}" \
  --clobber \
  "${MAC_ZIP}" "${WIN_ZIP}" "${LINUX_ZIP}"

BUILT_AT="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
UNITY_VER="$(basename "${UNITY_EDITOR_DIR}")"

python3 - "${REPO_ROOT}/build-cache.json" "${CACHE_TAG}" "${TREE_SHA}" "${BUILT_AT}" "${UNITY_VER}" \
  "${ARTIFACT_PREFIX}-raw-macos.zip" "${MAC_SHA}" \
  "${ARTIFACT_PREFIX}-raw-windows.zip" "${WIN_SHA}" \
  "${ARTIFACT_PREFIX}-raw-linux.zip" "${LINUX_SHA}" <<'PY'
import json
import sys

out_path, cache_tag, tree_sha, built_at, unity_ver, mac_a, mac_s, win_a, win_s, lin_a, lin_s = sys.argv[1:12]
manifest = {
    "schema_version": 1,
    "engine": "unity",
    "unity_version": unity_ver,
    "release_tag": cache_tag,
    "source_tree_sha256": tree_sha,
    "built_at_utc": built_at,
    "platforms": {
        "macos": {"asset_name": mac_a, "raw_zip_sha256": mac_s},
        "windows": {"asset_name": win_a, "raw_zip_sha256": win_s},
        "linux": {"asset_name": lin_a, "raw_zip_sha256": lin_s},
    },
}
with open(out_path, "w", encoding="utf-8") as fh:
    json.dump(manifest, fh, indent=2)
    fh.write("\n")
PY

printf 'Updated %s/build-cache.json. Commit and push it before tagging a release.\n' "${REPO_ROOT}"
