#!/bin/bash
set -euo pipefail

usage() {
  printf 'Usage: %s --payload-dir <linux-export-dir> --icon <icon.png> --version <vX.Y.Z> --out-dir <out> [--slug <slug>] [--app-name <name>] [--url-scheme <scheme>] [--homepage <url>] [--description <text>]\n' "${0##*/}" >&2
}

payload_dir=""
icon_path=""
version=""
out_dir=""
slug="popgun-arena"
app_name="PopGun Arena"
url_scheme="popgun"
homepage="https://github.com/Open-Makers/popgun-godot-sdk"
description=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --payload-dir)
      payload_dir="${2:-}"
      shift 2
      ;;
    --icon)
      icon_path="${2:-}"
      shift 2
      ;;
    --version)
      version="${2:-}"
      shift 2
      ;;
    --out-dir)
      out_dir="${2:-}"
      shift 2
      ;;
    --slug)
      slug="${2:-}"
      shift 2
      ;;
    --app-name)
      app_name="${2:-}"
      shift 2
      ;;
    --url-scheme)
      url_scheme="${2:-}"
      shift 2
      ;;
    --homepage)
      homepage="${2:-}"
      shift 2
      ;;
    --description)
      description="${2:-}"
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

if [[ -z "$payload_dir" || -z "$icon_path" || -z "$version" || -z "$out_dir" ]]; then
  usage
  exit 2
fi

if [[ -z "$description" ]]; then
  description="${app_name} - standalone multiplayer test game for PopGun Engine (no Godot required)"
fi

for cmd in nfpm appimagetool; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    printf 'error: required Linux packaging tool not found: %s\n' "$cmd" >&2
    exit 1
  fi
done

if [[ ! -f "$payload_dir/$slug" ]]; then
  printf 'error: %s binary not found in payload dir: %s\n' "$slug" "$payload_dir" >&2
  exit 1
fi

if [[ ! -f "$icon_path" ]]; then
  printf 'error: icon not found: %s\n' "$icon_path" >&2
  exit 1
fi

mkdir -p "$out_dir"
payload_dir="$(cd "$payload_dir" && pwd)"
icon_path="$(cd "$(dirname "$icon_path")" && pwd)/$(basename "$icon_path")"
out_dir="$(cd "$out_dir" && pwd)"
clean_version="${version#v}"

chmod 0755 "${payload_dir}/${slug}"

work_dir="$(mktemp -d)"
cleanup() { rm -rf "$work_dir"; }
trap cleanup EXIT

desktop_file="$work_dir/${slug}.desktop"
cat > "$desktop_file" <<EOF
[Desktop Entry]
Type=Application
Name=${app_name}
Comment=${description}
Exec=/opt/${slug}/${slug} -- %u
Icon=${slug}
Terminal=false
Categories=Game;
MimeType=x-scheme-handler/${url_scheme};
EOF

postinstall="$work_dir/postinstall.sh"
cat > "$postinstall" <<'EOF'
#!/bin/sh
set -e
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database -q /usr/share/applications || true
fi
EOF
chmod 0755 "$postinstall"

nfpm_cfg="$work_dir/nfpm.yaml"
cat > "$nfpm_cfg" <<EOF
name: ${slug}
arch: amd64
platform: linux
version: ${clean_version}
maintainer: Open Makers <hello@popgun.io>
description: ${description}
homepage: ${homepage}
license: Proprietary
contents:
  - src: ${payload_dir}/
    dst: /opt/${slug}
  - src: /opt/${slug}/${slug}
    dst: /usr/bin/${slug}
    type: symlink
  - src: ${desktop_file}
    dst: /usr/share/applications/${slug}.desktop
  - src: ${icon_path}
    dst: /usr/share/icons/hicolor/256x256/apps/${slug}.png
scripts:
  postinstall: ${postinstall}
  postremove: ${postinstall}
EOF

deb_out="$out_dir/${slug}-${version}-linux-amd64.deb"
rpm_out="$out_dir/${slug}-${version}-linux-x86_64.rpm"
appimage_out="$out_dir/${slug}-${version}-linux-x86_64.AppImage"

nfpm package --config "$nfpm_cfg" --packager deb --target "$deb_out"
nfpm package --config "$nfpm_cfg" --packager rpm --target "$rpm_out"

appdir="$work_dir/${slug}.AppDir"
mkdir -p "$appdir/usr/bin" "$appdir/usr/share/icons/hicolor/256x256/apps"
cp -a "${payload_dir}/." "${appdir}/usr/bin/"
chmod 0755 "$appdir/usr/bin/${slug}"
cp "$icon_path" "$appdir/${slug}.png"
cp "$icon_path" "$appdir/usr/share/icons/hicolor/256x256/apps/${slug}.png"

cat > "$appdir/${slug}.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=${app_name}
Comment=${description}
Exec=${slug} -- %u
Icon=${slug}
Terminal=false
Categories=Game;
EOF

cat > "$appdir/AppRun" <<EOF
#!/bin/sh
HERE="\$(dirname "\$(readlink -f "\$0")")"
exec "\$HERE/usr/bin/${slug}" "\$@"
EOF
chmod 0755 "$appdir/AppRun"

ARCH=x86_64 APPIMAGE_EXTRACT_AND_RUN=1 appimagetool "$appdir" "$appimage_out"
chmod 0755 "$appimage_out"

for f in "$deb_out" "$rpm_out" "$appimage_out"; do
  [[ -s "$f" ]] || { printf 'error: package was not created: %s\n' "$f" >&2; exit 1; }
done
printf 'Built Linux packages:\n  %s\n  %s\n  %s\n' "$deb_out" "$rpm_out" "$appimage_out"
