#!/bin/bash
echo -e ''
echo -e "\033[32m========Clash for OPNsense Скрипт установки всего пакета прокси-серверов в один клик=========\033[0m"
echo -e ''

# Определите переменную цвета
GREEN="\033[32m"
YELLOW="\033[33m"
RED="\033[31m"
RESET="\033[0m"

# Определите переменные каталога
ROOT="/usr/local"
BIN_DIR="$ROOT/bin"
WWW_DIR="$ROOT/www"
CONF_DIR="$ROOT/etc"
MENU_DIR="$ROOT/opnsense/mvc/app/models/OPNsense"
RC_DIR="$ROOT/etc/rc.d"
PLUGINS="$ROOT/etc/inc/plugins.inc.d"
ACTIONS="$ROOT/opnsense/service/conf/actions.d"
RC_CONF="/etc/rc.conf.d/"
CONFIG_FILE="/conf/config.xml"
TMP_FILE="/tmp/config.xml.tmp"
TIMESTAMP=$(date +%F-%H%M%S)
BACKUP_FILE="/conf/config.xml.bak.$TIMESTAMP"

# Определите функцию логирования.
log() {
    local color="$1"
    local message="$2"
    echo -e "${color}${message}${RESET}"
}

# Создать каталог
log "$YELLOW" "Создать каталог..."
mkdir -p "$CONF_DIR/clash" "$CONF_DIR/mosdns" || log "$RED" "Создание каталога не удалось！"

# Копирование файлов
log "$YELLOW" "Копирование файлов..."
log "$YELLOW" "Создать меню..."
log "$YELLOW" "Служба сборки..."
log "$YELLOW" "Добавить разрешения..."
chmod +x ./bin/* ./rc.d/*
cp -f bin/* "$BIN_DIR/" || log "$RED" "bin Копирование файла не удалось！"
cp -f www/* "$WWW_DIR/" || log "$RED" "www Копирование файла не удалось！"
cp -f rc.d/* "$RC_DIR/" || log "$RED" "rc.d Копирование файла не удалось！"
cp -f rc.conf/* "$RC_CONF/" || log "$RED" "rc.conf Копирование файла не удалось！"
cp -f plugins/* "$PLUGINS/" || log "$RED" "plugins Копирование файла не удалось！"
cp -f actions/* "$ACTIONS/" || log "$RED" "actions Копирование файла не удалось！"
cp -R -f menu/* "$MENU_DIR/" || log "$RED" "menu Копирование файла не удалось！"
cp -R -f conf/* "$CONF_DIR/clash/" || log "$RED" "conf Копирование файла не удалось！"
cp -R -f mosdns/* "$CONF_DIR/mosdns/" || log "$RED" "mosdns Копирование файла не удалось！"

# Создать новую программу подписки
log "$YELLOW" "Добавить подписку..."
cat>/usr/bin/sub<<EOF
# Начните подписку на программу Clash
bash /usr/local/etc/clash/sub/sub.sh
EOF
chmod +x /usr/bin/sub

# Установка bash
log "$GREEN" "Установка bash..."
if ! pkg info -q bash > /dev/null 2>&1; then
  pkg install -y bash > /dev/null 2>&1
fi

# Запуск интерфейса TUN
log "$YELLOW" "запуск clash..."
service clash restart > /dev/null 2>&1
service mosdns restart > /dev/null 2>&1
echo ""

# Резервное копирование файлов конфигурации
cp "$CONFIG_FILE" "$BACKUP_FILE" || {
  echo "Резервное копирование конфигурации не удалось, операция прервана！"
  echo ""
  exit 1
}

# Добавить интерфейс настройки TUN
log "$YELLOW" "добавить tun_3000 интерфейс..."
if grep -q "<if>tun_3000</if>" "$CONFIG_FILE"; then
  log "$CYAN" "Если интерфейс с таким же именем уже существует, проигнорируйте его."
else
  awk '
  BEGIN { inserted = 0 }
  {
    print
    if ($0 ~ /<\/lo0>/ && inserted == 0) {
      print "    <opt10>"
      print "      <if>tun_3000</if>"
      print "      <descr>TUN</descr>"
      print "      <enable>1</enable>"
      print "    </opt10>"
      inserted = 1
    }
  }
  ' "$CONFIG_FILE" > "$TMP_FILE" && mv "$TMP_FILE" "$CONFIG_FILE"
  echo "Добавление интерфейса завершено"
fi
echo ""

# Добавить правила брандмауэра. Разрешите подсетям TUN взаимодействовать друг с другом
log "$YELLOW" "Добавить правила брандмауэра..."
if grep -q "c0398153-597b-403b-9069-734734b46497" "$CONFIG_FILE"; then
  log "$CYAN" "Если существует правило, запрещающее дублирование имен, игнорируйте его."
else
  awk '
  /<filter>/ {
    print
    print "    <rule uuid=\"c0398153-597b-403b-9069-734734b46497\">"
    print "      <type>pass</type>"
    print "      <interface>opt10</interface>"
    print "      <ipprotocol>inet</ipprotocol>"
    print "      <statetype>keep state</statetype>"
    print "      <direction>in</direction>"
    print "      <quick>1</quick>"
    print "      <source>"
    print "        <network>opt10</network>"
    print "      </source>"
    print "      <destination>"
    print "        <network>opt10</network>"
    print "      </destination>"
    print "    </rule>"
    next
  }
  { print }
  ' "$CONFIG_FILE" > "$TMP_FILE" && mv "$TMP_FILE" "$CONFIG_FILE"
  echo "Добавление правила завершено"
fi
  echo ""

# Измените порт Unbound на 5355
sleep 1
log "$YELLOW" "Изменить несвязанный порт..."

PORT_OK=$(awk '
BEGIN {
  in_unbound = 0
  in_general = 0
}
/<unboundplus[^>]*>/ { in_unbound = 1 }
/<\/unboundplus>/ { in_unbound = 0 }
{
  if (in_unbound && /<general>/) {
    in_general = 1
  }
  if (in_unbound && /<\/general>/) {
    in_general = 0
  }
  if (in_unbound && in_general && /<port>5355<\/port>/) {
    print "yes"
    exit
  }
}
' "$CONFIG_FILE")

if [ "$PORT_OK" = "yes" ]; then
  echo "Порт уже равен 5355, пропустите этот шаг."
else
  awk '
  BEGIN {
    in_unbound = 0
    in_general = 0
    port_handled = 0
  }
  {
    if ($0 ~ /<unboundplus[^>]*>/) {
      in_unbound = 1
    }
    if ($0 ~ /<\/unboundplus>/) {
      in_unbound = 0
    }

    if (in_unbound && $0 ~ /<general>/) {
      in_general = 1
      print
      next
    }

    if (in_unbound && in_general && $0 ~ /<\/general>/) {
      if (port_handled == 0) {
        print "        <port>5355</port>"
        port_handled = 1
      }
      in_general = 0
      print
      next
    }

    if (in_unbound && in_general && $0 ~ /<port>.*<\/port>/ && port_handled == 0) {
      sub(/<port>.*<\/port>/, "<port>5355</port>")
      port_handled = 1
      print
      next
    }

    print
  }
  ' "$CONFIG_FILE" > "$TMP_FILE"

  if [ -s "$TMP_FILE" ]; then
    mv "$TMP_FILE" "$CONFIG_FILE"
    echo "Порт настроен на 5355"
  else
    log "$RED" "Внесение изменений не удалось, пожалуйста, проверьте файл конфигурации."
  fi
fi
echo ""

# Удалить кеш меню
rm -f /var/lib/php/tmp/opnsense_menu_cache.xml
rm -f /var/lib/php/tmp/opnsense_acl_cache.json

# Перезагрузить configd
log "$YELLOW" "перезагрузить configd..."
service configd restart > /dev/null 2>&1
echo ""

# Перезапуск Unbound DNS
log "$YELLOW" "Перезапуск Unbound DNS..."
configctl unbound restart > /dev/null 2>&1
echo ""

# Перезагрузить правила брандмауэра
log "$YELLOW" "Перезагрузить правила брандмауэра..."
configctl filter reload > /dev/null 2>&1
echo ""

# Подсказка о завершении
log "$GREEN" "Установка завершена, пожалуйста, перейдите по ссылке. VPN > Proxy Suite. Настройте систему. Для получения подробной информации о процессе настройки обратитесь к руководству по настройке."
echo ""