#!/bin/sh
# os-mihomo uninstaller for OPNsense
# Pass --purge to also remove /usr/local/etc/mihomo (config.yaml and cached providers)
set -eu

PURGE=0
if [ "${1:-}" = "--purge" ]; then
    PURGE=1
fi

GREEN="\033[32m"
YELLOW="\033[33m"
RESET="\033[0m"

log() {
    printf "%b%s%b\n" "$1" "$2" "$RESET"
}

log "$YELLOW" "=== Uninstalling os-mihomo plugin ==="

# 1. Stop services cleanly (also removes Unbound drop-in)
if [ -x /usr/local/etc/rc.d/mihomo ]; then
    /usr/local/etc/rc.d/mihomo onestop >/dev/null 2>&1 || true
fi
if [ -x /usr/local/etc/rc.d/mihomo_tun ]; then
    /usr/local/etc/rc.d/mihomo_tun onestop >/dev/null 2>&1 || true
fi

# 2. Ensure Unbound drop-in is removed and Unbound is reloaded
if [ -f /usr/local/etc/unbound.opnsense.d/mihomo_forward.conf ]; then
    rm -f /usr/local/etc/unbound.opnsense.d/mihomo_forward.conf
    configctl unbound reload >/dev/null 2>&1 || configctl unbound restart >/dev/null 2>&1 || true
fi

# 3. Remove plugin files, scripts, rc.d, rc.conf.d, binaries
rm -rf /usr/local/opnsense/mvc/app/controllers/OPNsense/Mihomo
rm -rf /usr/local/opnsense/mvc/app/models/OPNsense/Mihomo
rm -rf /usr/local/opnsense/mvc/app/views/OPNsense/Mihomo
rm -rf /usr/local/opnsense/scripts/OPNsense/Mihomo
rm -rf /usr/local/opnsense/service/templates/OPNsense/Mihomo
rm -f /usr/local/opnsense/service/conf/actions.d/actions_mihomo.conf
rm -f /usr/local/etc/inc/plugins.inc.d/mihomo.inc
rm -f /usr/local/etc/rc.d/mihomo /usr/local/etc/rc.d/mihomo_tun
rm -f /etc/rc.conf.d/mihomo /etc/rc.conf.d/mihomo_tun
rm -f /usr/local/bin/mihomo /usr/local/bin/hev-socks5-tunnel /usr/local/bin/tun2socks

if [ "$PURGE" -eq 1 ]; then
    rm -rf /usr/local/etc/mihomo
    rm -f /var/log/mihomo.log /var/log/mihomo_tun.log
    log "$YELLOW" "Purged /usr/local/etc/mihomo and logs."
else
    log "$YELLOW" "Preserved /usr/local/etc/mihomo (pass --purge to delete)."
fi

# 4. Clear caches and restart configd
rm -f /var/lib/php/tmp/opnsense_menu_cache.xml \
      /var/lib/php/tmp/opnsense_acl_cache.json \
      /tmp/opnsense_menu_cache.xml \
      /tmp/opnsense_acl_cache.json

service configd restart >/dev/null 2>&1 || true

log "$GREEN" "os-mihomo uninstalled cleanly. If you manually assigned tun_3000 / Gateway / PBR rules in OPNsense, remove them in the Web UI."
