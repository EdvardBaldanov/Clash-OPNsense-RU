#!/bin/sh
# Build universal FreeBSD/OPNsense package os-mihomo-<version>.pkg using `pkg create`.
# Run on FreeBSD or OPNsense: sh build-pkg.sh [version]
set -eu

PKG_NAME="os-mihomo"
PKG_VERSION="${1:-1.0}"
MIHOMO_VERSION="${MIHOMO_VERSION:-v1.19.35}"
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
OUT_DIR="${SCRIPT_DIR}/dist"
STAGE=$(mktemp -d /tmp/os-mihomo-pkg.XXXXXX)
trap 'rm -rf "$STAGE"' EXIT

mkdir -p "$OUT_DIR" "${STAGE}/root/usr/local/etc" "${STAGE}/root/usr/local/opnsense" "${STAGE}/root/usr/local/etc/mihomo"

# Stage plugin files
cp -R "${SCRIPT_DIR}/src/etc/"* "${STAGE}/root/usr/local/etc/"
cp -R "${SCRIPT_DIR}/src/opnsense/"* "${STAGE}/root/usr/local/opnsense/"
cp -f "${SCRIPT_DIR}/src/usr/local/etc/mihomo/config.yaml.sample" "${STAGE}/root/usr/local/etc/mihomo/config.yaml.sample"

chmod 755 "${STAGE}/root/usr/local/etc/rc.d/mihomo" \
          "${STAGE}/root/usr/local/etc/rc.d/mihomo_tun" \
          "${STAGE}/root/usr/local/opnsense/scripts/OPNsense/Mihomo/mihomo_ctl.py"

# Build plist with explicit paths
PLIST="${STAGE}/plist"
(cd "${STAGE}/root" && find usr -type f | sort | sed 's|^|/|') > "$PLIST"

# Generate +MANIFEST (arch-independent FreeBSD:*:* so it works on OPNsense 25.x/26.x amd64 & arm64)
cat > "${STAGE}/+MANIFEST" <<EOF
name: "${PKG_NAME}"
version: "${PKG_VERSION}"
origin: "net/os-mihomo"
comment: "Mihomo (MetaCubeX) transparent proxy with Unbound DNS and TUN support"
desc: "Native OPNsense MVC plugin for MetaCubeX/mihomo with built-in Unbound DNS forwarding, FreeBSD TCP+UDP TUN (hev-socks5-tunnel), bilingual EN/RU UI, and native proxy-providers."
maintainer: "edvardbaldanov@gmail.com"
www: "https://github.com/EdvardBaldanov/Clash-OPNsense-RU"
prefix: "/usr/local"
abi: "FreeBSD:*:*"
arch: "freebsd:*:*"
categories: [ "net" ]
EOF

# +POST_INSTALL: initialize config, download official binaries with SHA256 check, refresh OPNsense caches
cat > "${STAGE}/+POST_INSTALL" <<'EOF'
#!/bin/sh
set -eu

MIHOMO_VERSION="${MIHOMO_VERSION:-v1.19.35}"
mkdir -p /usr/local/etc/mihomo /usr/local/etc/unbound.opnsense.d

if [ ! -f /usr/local/etc/mihomo/config.yaml ] && [ -f /usr/local/etc/mihomo/config.yaml.sample ]; then
    cp /usr/local/etc/mihomo/config.yaml.sample /usr/local/etc/mihomo/config.yaml
    RAND_SECRET=$(openssl rand -hex 16 2>/dev/null || echo "change-me-now")
    sed -i '' "s/^secret: ''/secret: '${RAND_SECRET}'/" /usr/local/etc/mihomo/config.yaml
    chmod 600 /usr/local/etc/mihomo/config.yaml
    echo "os-mihomo: created initial /usr/local/etc/mihomo/config.yaml with random API secret."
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
        echo "os-mihomo: unsupported arch ${ARCH}, skipping binary download."
        exit 0
        ;;
esac

TMP_DIR=$(mktemp -d /tmp/os-mihomo-postinstall.XXXXXX)
trap 'rm -rf "$TMP_DIR"' EXIT

if [ ! -x /usr/local/bin/mihomo ]; then
    echo "os-mihomo: downloading MetaCubeX/mihomo ${MIHOMO_VERSION} (${MIHOMO_ASSET})..."
    MIHOMO_URL="https://github.com/MetaCubeX/mihomo/releases/download/${MIHOMO_VERSION}/${MIHOMO_ASSET}"
    if curl -fsSL --retry 3 -o "${TMP_DIR}/mihomo.gz" "$MIHOMO_URL"; then
        EXPECTED_SHA=$(curl -fsSL "https://api.github.com/repos/MetaCubeX/mihomo/releases/tags/${MIHOMO_VERSION}" 2>/dev/null \
            | /usr/local/bin/python3 -c '
import json, sys
data = json.load(sys.stdin)
for a in data.get("assets", []):
    if a.get("name") == sys.argv[1]:
        d = a.get("digest") or ""
        if d.startswith("sha256:"):
            print(d.split(":", 1)[1].strip().lower())
            break
' "$MIHOMO_ASSET" 2>/dev/null || true)
        if [ -n "$EXPECTED_SHA" ]; then
            ACTUAL_SHA=$(sha256 -q "${TMP_DIR}/mihomo.gz")
            if [ "$ACTUAL_SHA" != "$EXPECTED_SHA" ]; then
                echo "os-mihomo: ERROR SHA256 mismatch for ${MIHOMO_ASSET}!"
                exit 1
            fi
            echo "os-mihomo: SHA256 verified (${ACTUAL_SHA})"
        fi
        gunzip -c "${TMP_DIR}/mihomo.gz" > "${TMP_DIR}/mihomo"
        chmod 755 "${TMP_DIR}/mihomo"
        mv -f "${TMP_DIR}/mihomo" /usr/local/bin/mihomo
    else
        echo "os-mihomo: WARNING failed to download mihomo binary (you can retry via Update Core in UI)."
    fi
fi

if [ "$TUN_TYPE" = "hev" ] && [ ! -x /usr/local/bin/hev-socks5-tunnel ]; then
    echo "os-mihomo: downloading hev-socks5-tunnel (freebsd-x86_64)..."
    if curl -fsSL --retry 3 -o "${TMP_DIR}/hev-socks5-tunnel" "https://github.com/heiher/hev-socks5-tunnel/releases/latest/download/hev-socks5-tunnel-freebsd-x86_64"; then
        chmod 755 "${TMP_DIR}/hev-socks5-tunnel"
        mv -f "${TMP_DIR}/hev-socks5-tunnel" /usr/local/bin/hev-socks5-tunnel
    fi
elif [ "$TUN_TYPE" = "xjasonlyu" ] && [ ! -x /usr/local/bin/tun2socks ]; then
    echo "os-mihomo: downloading tun2socks (freebsd-arm64)..."
    if curl -fsSL --retry 3 -o "${TMP_DIR}/tun2socks.zip" "https://github.com/xjasonlyu/tun2socks/releases/latest/download/tun2socks-freebsd-arm64.zip"; then
        unzip -q -o "${TMP_DIR}/tun2socks.zip" -d "${TMP_DIR}/t2s"
        T2S_BIN=$(find "${TMP_DIR}/t2s" -type f -name 'tun2socks*' | head -n 1)
        if [ -n "$T2S_BIN" ]; then
            chmod 755 "$T2S_BIN"
            mv -f "$T2S_BIN" /usr/local/bin/tun2socks
        fi
    fi
fi

rm -f /var/lib/php/tmp/opnsense_menu_cache.xml \
      /var/lib/php/tmp/opnsense_acl_cache.json \
      /tmp/opnsense_menu_cache.xml \
      /tmp/opnsense_acl_cache.json

service configd restart >/dev/null 2>&1 || true
configctl template reload OPNsense/Mihomo >/dev/null 2>&1 || true
echo "os-mihomo installed! Open OPNsense Web UI -> VPN -> Mihomo."
EOF

# +PRE_DEINSTALL: stop services cleanly and remove Unbound forwarding drop-in
cat > "${STAGE}/+PRE_DEINSTALL" <<'EOF'
#!/bin/sh
if [ -x /usr/local/etc/rc.d/mihomo ]; then
    /usr/local/etc/rc.d/mihomo onestop >/dev/null 2>&1 || true
fi
if [ -x /usr/local/etc/rc.d/mihomo_tun ]; then
    /usr/local/etc/rc.d/mihomo_tun onestop >/dev/null 2>&1 || true
fi
if [ -f /usr/local/etc/unbound.opnsense.d/mihomo_forward.conf ]; then
    rm -f /usr/local/etc/unbound.opnsense.d/mihomo_forward.conf
    configctl unbound reload >/dev/null 2>&1 || configctl unbound restart >/dev/null 2>&1 || true
fi
EOF

# +POST_DEINSTALL: clear OPNsense caches and reload configd
cat > "${STAGE}/+POST_DEINSTALL" <<'EOF'
#!/bin/sh
rm -f /etc/rc.conf.d/mihomo /etc/rc.conf.d/mihomo_tun
rm -f /usr/local/bin/mihomo /usr/local/bin/hev-socks5-tunnel /usr/local/bin/tun2socks
rm -f /var/lib/php/tmp/opnsense_menu_cache.xml \
      /var/lib/php/tmp/opnsense_acl_cache.json \
      /tmp/opnsense_menu_cache.xml \
      /tmp/opnsense_acl_cache.json
service configd restart >/dev/null 2>&1 || true
echo "os-mihomo removed. User config in /usr/local/etc/mihomo/config.yaml was preserved."
EOF

pkg create -m "${STAGE}" -p "$PLIST" -r "${STAGE}/root" -o "$OUT_DIR"
ls -lh "${OUT_DIR}/${PKG_NAME}-${PKG_VERSION}.pkg"
