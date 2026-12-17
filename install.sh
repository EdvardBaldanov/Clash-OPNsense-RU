#!/bin/sh
# os-mihomo installer for OPNsense 25.x / 26.x (FreeBSD amd64 / arm64)
set -eu

MIHOMO_VERSION="${MIHOMO_VERSION:-v1.19.35}"
HEV_VERSION="${HEV_VERSION:-latest}"
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

GREEN="\033[32m"
YELLOW="\033[33m"
RED="\033[31m"
RESET="\033[0m"

log() {
    printf "%b%s%b\n" "$1" "$2" "$RESET"
}

if [ "$(id -u)" -ne 0 ]; then
    log "$RED" "Please run install.sh as root."
    exit 1
fi

ARCH=$(uname -m)
case "$ARCH" in
    amd64|x86_64)
        MIHOMO_ASSET="mihomo-freebsd-amd64-compatible-${MIHOMO_VERSION}.gz"
        TUN_TYPE="hev"
        ;;
    arm64|aarch64)
        MIHOMO_ASSET="mihomo-freebsd-arm64-${MIHOMO_VERSION}.gz"
        TUN_TYPE="xjasonlyu"
        ;;
    *)
        log "$RED" "Unsupported architecture: $ARCH (supported: amd64, arm64)"
        exit 1
        ;;
esac

log "$GREEN" "=== Installing os-mihomo plugin for OPNsense (${ARCH}) ==="

# 1. Copy plugin MVC, templates, actions, scripts, rc.d, plugins.inc.d
log "$YELLOW" "[1/5] Copying plugin files into /usr/local..."
mkdir -p /usr/local/etc/mihomo /usr/local/etc/unbound.opnsense.d /usr/local/opnsense
cp -R "${SCRIPT_DIR}/src/etc/"* /usr/local/etc/
cp -R "${SCRIPT_DIR}/src/opnsense/"* /usr/local/opnsense/
cp -f "${SCRIPT_DIR}/src/usr/local/etc/mihomo/config.yaml.sample" /usr/local/etc/mihomo/config.yaml.sample

chmod 755 /usr/local/etc/rc.d/mihomo /usr/local/etc/rc.d/mihomo_tun
chmod 755 /usr/local/opnsense/scripts/OPNsense/Mihomo/mihomo_ctl.py

# Initialize config.yaml with random secret on first install
if [ ! -f /usr/local/etc/mihomo/config.yaml ]; then
    cp /usr/local/etc/mihomo/config.yaml.sample /usr/local/etc/mihomo/config.yaml
    RAND_SECRET=$(openssl rand -hex 16 2>/dev/null || echo "change-me-now")
    sed -i '' "s/^secret: ''/secret: '${RAND_SECRET}'/" /usr/local/etc/mihomo/config.yaml
    chmod 600 /usr/local/etc/mihomo/config.yaml
    log "$GREEN" "Created initial /usr/local/etc/mihomo/config.yaml with auto-generated API secret."
fi

# 2. Download official MetaCubeX/mihomo FreeBSD binary
log "$YELLOW" "[2/5] Downloading MetaCubeX/mihomo ${MIHOMO_VERSION} (${MIHOMO_ASSET})..."
TMP_DIR=$(mktemp -d /tmp/os-mihomo-install.XXXXXX)
trap 'rm -rf "$TMP_DIR"' EXIT

MIHOMO_URL="https://github.com/MetaCubeX/mihomo/releases/download/${MIHOMO_VERSION}/${MIHOMO_ASSET}"
curl -fsSL --retry 3 -o "${TMP_DIR}/mihomo.gz" "$MIHOMO_URL"

# Verify SHA256 against GitHub Releases API digest when available
EXPECTED_SHA=$(curl -fsSL "https://api.github.com/repos/MetaCubeX/mihomo/releases/tags/${MIHOMO_VERSION}" 2>/dev/null \
    | /usr/local/bin/python3 -c '
import json, sys
data = json.load(sys.stdin)
target = sys.argv[1]
for a in data.get("assets", []):
    if a.get("name") == target:
        d = a.get("digest") or ""
        if d.startswith("sha256:"):
            print(d.split(":", 1)[1].strip().lower())
            break
' "$MIHOMO_ASSET" 2>/dev/null || true)

if [ -n "$EXPECTED_SHA" ]; then
    ACTUAL_SHA=$(sha256 -q "${TMP_DIR}/mihomo.gz" 2>/dev/null || sha256sum "${TMP_DIR}/mihomo.gz" | awk '{print $1}')
    if [ "$ACTUAL_SHA" != "$EXPECTED_SHA" ]; then
        log "$RED" "SHA256 verification failed for ${MIHOMO_ASSET}! Expected ${EXPECTED_SHA}, got ${ACTUAL_SHA}"
        exit 1
    fi
    log "$GREEN" "SHA256 verified: ${ACTUAL_SHA}"
fi

gunzip -c "${TMP_DIR}/mihomo.gz" > "${TMP_DIR}/mihomo"
chmod 755 "${TMP_DIR}/mihomo"
"${TMP_DIR}/mihomo" -v >/dev/null
mv -f "${TMP_DIR}/mihomo" /usr/local/bin/mihomo
log "$GREEN" "Installed /usr/local/bin/mihomo ($(/usr/local/bin/mihomo -v | head -n 1))"

# 3. Download TUN companion binary (hev-socks5-tunnel on amd64, tun2socks on arm64)
log "$YELLOW" "[3/5] Installing FreeBSD TUN companion (${TUN_TYPE})..."
if [ "$TUN_TYPE" = "hev" ]; then
    HEV_URL="https://github.com/heiher/hev-socks5-tunnel/releases/latest/download/hev-socks5-tunnel-freebsd-x86_64"
    curl -fsSL --retry 3 -o "${TMP_DIR}/hev-socks5-tunnel" "$HEV_URL"
    chmod 755 "${TMP_DIR}/hev-socks5-tunnel"
    mv -f "${TMP_DIR}/hev-socks5-tunnel" /usr/local/bin/hev-socks5-tunnel
    log "$GREEN" "Installed /usr/local/bin/hev-socks5-tunnel"
else
    T2S_URL="https://github.com/xjasonlyu/tun2socks/releases/latest/download/tun2socks-freebsd-arm64.zip"
    curl -fsSL --retry 3 -o "${TMP_DIR}/tun2socks.zip" "$T2S_URL"
    unzip -q -o "${TMP_DIR}/tun2socks.zip" -d "${TMP_DIR}/t2s"
    T2S_BIN=$(find "${TMP_DIR}/t2s" -type f -name 'tun2socks*' | head -n 1)
    chmod 755 "$T2S_BIN"
    mv -f "$T2S_BIN" /usr/local/bin/tun2socks
    log "$GREEN" "Installed /usr/local/bin/tun2socks"
fi

# 4. Ensure PyYAML is available for config.yaml key sync (optional, script has fallback)
log "$YELLOW" "[4/5] Checking Python YAML support..."
if ! /usr/local/bin/python3 -c "import yaml" >/dev/null 2>&1; then
    PY_PREFIX=$(/usr/local/bin/python3 -c 'import sys; print(f"py{sys.version_info.major}{sys.version_info.minor}")' 2>/dev/null || echo "py311")
    ASSUME_ALWAYS_YES=yes pkg install -y "${PY_PREFIX}-pyyaml" >/dev/null 2>&1 || \
        ASSUME_ALWAYS_YES=yes pkg install -y "${PY_PREFIX}-yaml" >/dev/null 2>&1 || true
fi

# 5. Refresh OPNsense caches and reload configd/templates
log "$YELLOW" "[5/5] Reloading OPNsense menu, ACL, and configd..."
rm -f /var/lib/php/tmp/opnsense_menu_cache.xml \
      /var/lib/php/tmp/opnsense_acl_cache.json \
      /tmp/opnsense_menu_cache.xml \
      /tmp/opnsense_acl_cache.json

service configd restart >/dev/null 2>&1 || true
configctl template reload OPNsense/Mihomo >/dev/null 2>&1 || true

log "$GREEN" "Installation complete! Open OPNsense Web UI -> VPN -> Mihomo."
log "$YELLOW" "Note: /conf/config.xml was NOT modified. Follow the Setup Guide tab to assign tun_3000 and PBR rules."
