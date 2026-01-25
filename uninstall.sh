#!/bin/bash

echo -e ''
echo -e "\033[32m========Clash for OPNsense Скрипт удаления всех прокси-пакетов одним щелчком мыши=========\033[0m"
echo -e ''

# Определите переменную цвета
GREEN="\033[32m"
YELLOW="\033[33m"
RED="\033[31m"
RESET="\033[0m"

# Определите функцию логирования.
log() {
    local color="$1"
    local message="$2"
    echo -e "${color}${message}${RESET}"
}

# Удалите программы и настройки.
log "$YELLOW" "Пожалуйста, подождите, пока будет удалена программа-агент и ее конфигурация..."
# Удалить конфигурацию
rm -rf /usr/local/etc/clash
rm -rf /usr/local/etc/mosdns

# удалить rc.d
rm -f /usr/local/etc/rc.d/clash
rm -f /usr/local/etc/rc.d/mosdns

# удалить rc.conf
rm -f /etc/rc.conf.d/clash
rm -f /etc/rc.conf.d/mosdns

# удалить action
rm -f /usr/local/opnsense/service/conf/actions.d/actions_clash.conf
rm -f /usr/local/opnsense/service/conf/actions.d/actions_mosdns.conf

# Удалить меню и кэш
rm -rf /usr/local/opnsense/mvc/app/models/OPNsense/Magic

# удалитьinc
rm -f /usr/local/etc/inc/plugins.inc.d/clash.inc
rm -f /usr/local/etc/inc/plugins.inc.d/mosdns.inc

# удалитьphp
rm -f /usr/local/www/services_clash.php
rm -f /usr/local/www/services_mosdns.php
rm -f /usr/local/www/status_clash_logs.php
rm -f /usr/local/www/status_clash.php
rm -f /usr/local/www/status_mosdns_logs.php
rm -f /usr/local/www/status_mosdns.php
rm -f /usr/local/www/sub.php

# Удалить программу
rm -f /usr/local/bin/clash
rm -f /usr/local/bin/mosdns
echo ""

# Перезапустите все службы.
log "$YELLOW" "Пожалуйста, подождите, пока все изменения будут применены заново...."
/usr/local/etc/rc.reload_all >/dev/null 2>&1
service configd restart > /dev/null 2>&1
echo ""

# Запрос на завершение
log "$GREEN" "Удаление завершено. Пожалуйста, удалите интерфейс TUN вручную и измените порт Unbound DNS обратно на 53."
echo ""