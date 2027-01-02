#!/bin/bash
set -euo pipefail

usage() {
  printf 'Usage: %s --payload-dir <windows-export-dir> --version <version> --out <output.exe> [--product-name <name>] [--exe-name <exe>] [--uninstall-key <key>] [--url-scheme <scheme>] [--welcome-note <text>]\n' "${0##*/}" >&2
}

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
payload_dir=""
version=""
outfile=""
product_name="PopGun Arena"
exe_name="PopGunArena.exe"
uninstall_key="PopGunArena"
url_scheme="popgun"
welcome_note="(no Godot or SDK installation required)"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --payload-dir)
      payload_dir="${2:-}"
      shift 2
      ;;
    --version)
      version="${2:-}"
      shift 2
      ;;
    --out)
      outfile="${2:-}"
      shift 2
      ;;
    --product-name)
      product_name="${2:-}"
      shift 2
      ;;
    --exe-name)
      exe_name="${2:-}"
      shift 2
      ;;
    --uninstall-key)
      uninstall_key="${2:-}"
      shift 2
      ;;
    --url-scheme)
      url_scheme="${2:-}"
      shift 2
      ;;
    --welcome-note)
      welcome_note="${2:-}"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      usage
      exit 2
      ;;
  esac
done

if [[ -z "$payload_dir" || -z "$version" || -z "$outfile" ]]; then
  usage
  exit 2
fi

if ! command -v makensis >/dev/null 2>&1; then
  printf 'error: makensis not found. Install the nsis package.\n' >&2
  exit 1
fi

if [[ ! -f "$payload_dir/$exe_name" ]]; then
  printf 'error: %s not found in payload dir: %s\n' "$exe_name" "$payload_dir" >&2
  exit 1
fi

mkdir -p "$(dirname "$outfile")"
payload_dir="$(cd "$payload_dir" && pwd)"
outfile="$(cd "$(dirname "$outfile")" && pwd)/$(basename "$outfile")"

makensis -V3 \
  -DVERSION="$version" \
  -DPAYLOAD_DIR="$payload_dir" \
  -DOUTFILE="$outfile" \
  -DPRODUCT_NAME="$product_name" \
  -DPRODUCT_EXE="$exe_name" \
  -DUNINSTALL_ID="$uninstall_key" \
  -DURL_SCHEME="$url_scheme" \
  -DWELCOME_NOTE="$welcome_note" \
  "$script_dir/popgun-arena.nsi"

[[ -s "$outfile" ]] || { printf 'error: installer was not created: %s\n' "$outfile" >&2; exit 1; }
printf 'Built Windows %s NSIS installer: %s\n' "$product_name" "$outfile"
