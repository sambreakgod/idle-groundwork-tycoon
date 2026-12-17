#!/usr/bin/env bash
set -euo pipefail

install_root="${GROUNDWORKS_GODOT_DIR:-$PWD/.runtime/godot-4.3}"
mkdir -p "$install_root"
install_root="$(cd "$install_root" && pwd)"
cd "$install_root"

release="https://github.com/godotengine/godot-builds/releases/download/4.3-stable"
binary="Godot_v4.3-stable_linux.x86_64"
templates="Godot_v4.3-stable_export_templates.tpz"
template_dir="data/godot/export_templates/4.3.stable"
mkdir -p "$template_dir" cache config

verify() {
    awk -v asset="$1" '$2 == asset { print }' SHA512-SUMS.txt | sha512sum --check
}

if [[ ! -f SHA512-SUMS.txt ]]; then
    curl -fsSL --retry 2 "$release/SHA512-SUMS.txt" -o SHA512-SUMS.txt.download
    mv SHA512-SUMS.txt.download SHA512-SUMS.txt
fi
for asset in "$binary.zip" "$templates"; do
    if [[ ! -f "$asset" ]] || ! verify "$asset"; then
        curl -fsSL --retry 2 "$release/$asset" -o "$asset.download"
        mv "$asset.download" "$asset"
    fi
    verify "$asset"
done
unzip -qo "$binary.zip" "$binary"
unzip -joq "$templates" 'templates/web_nothreads*' 'templates/version.txt' -d "$template_dir"
cat > godot <<'WRAPPER'
#!/usr/bin/env bash
set -euo pipefail
tool_root="$(cd "$(dirname "$0")" && pwd)"
export XDG_DATA_HOME="$tool_root/data"
export XDG_CACHE_HOME="$tool_root/cache"
export XDG_CONFIG_HOME="$tool_root/config"
exec "$tool_root/Godot_v4.3-stable_linux.x86_64" "$@"
WRAPPER
chmod +x godot
./godot --version
