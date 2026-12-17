# os-mihomo — Mihomo Plugin for OPNsense (EN / RU)

Современный нативный MVC-плагин **Mihomo (MetaCubeX)** для **OPNsense 25.x / 26.x** (FreeBSD `amd64` / `arm64`) без MosDNS, без правки `/conf/config.xml` скриптами и без сторонних онлайн-конвертеров подписок.

> **Modern native OPNsense MVC plugin** for official [MetaCubeX/mihomo](https://github.com/MetaCubeX/mihomo) (`v1.19.35+`) with built-in Unbound DNS forwarding, FreeBSD TCP+UDP TUN (`hev-socks5-tunnel`), bilingual **EN / RU** UI, and native `proxy-providers` subscription support.

---

## Ключевые возможности

- **Нативный MVC-плагин OPNsense (`VPN → Mihomo`)**: Phalcon MVC + Volt + REST API + `ACL.xml` + `configd` + Jinja2-шаблоны. Все эндпоинты защищены авторизацией и CSRF OPNsense.
- **Два языка (EN / RU)**: автоматическое определение языка OPNsense + переключатель в интерфейсе плагина. Системный `/usr/local/share/locale/.../OPNsense.mo` **не модифицируется**.
- **Работа со встроенным Unbound (без MosDNS)**:
  - Unbound остаётся на порту `:53` (LAN, DHCP, Host Overrides, блоклисты работают штатно).
  - Mihomo слушает DNS на `127.0.0.1:5353`.
  - При старте Mihomo плагин создаёт drop-in `/usr/local/etc/unbound.opnsense.d/mihomo_forward.conf` (проверяя конфликт `forward-zone: "."` и прогоняя `configctl unbound check` с автооткатом), а при остановке Mihomo автоматически удаляет его.
- **Полный TCP + UDP TUN на официальном `MetaCubeX/mihomo`**:
  - Официальный FreeBSD-бинарник `MetaCubeX/mihomo v1.19.35+` + лёгкий `hev-socks5-tunnel` (`amd64`, ~2–5 МБ RAM; `tun2socks` для `arm64`).
  - Конфиг `tun2socks.yml` рендерится шаблоном OPNsense из `mixed_port` (единый источник правды).
  - В настройках заложен переключатель `tun_mode` (`tun2socks` / `native` / `off`) для бесшовного перехода на нативный FreeBSD TUN в будущем.
- **Подписки без `subconverters.com`**: используется встроенный парсер Mihomo (`proxy-providers`), который нативно понимает Clash YAML и Base64/plain ссылки (`vless`, `vmess`, `trojan`, `ss`, `hysteria2`, `tuic`, `anytls` и др.).
- **Безопасное редактирование `config.yaml`**: валидация через `mihomo -t` перед сохранением, автобэкап `.bak`, синхронизация только системных ключей из вкладки *Settings*, автогенерация случайного `secret`.

---

## Установка на OPNsense одной командой (рекомендуется)

```sh
pkg add -f https://github.com/EdvardBaldanov/Clash-OPNsense-RU/releases/latest/download/os-mihomo-1.0.pkg
```

Пакет `os-mihomo-1.0.pkg` универсален (`FreeBSD:*:*`, подходит для OPNsense 25.x / 26.x на `amd64` и `arm64`), сам скачивает официальный `MetaCubeX/mihomo v1.19.35` (с проверкой SHA256) и `hev-socks5-tunnel`, создаёт стартовый `config.yaml` со случайным `secret` и обновляет меню **VPN → Mihomo**.

Удаление пакета:
```sh
pkg delete -y os-mihomo
```

### Альтернатива: установка из исходников

```sh
git clone https://github.com/EdvardBaldanov/Clash-OPNsense-RU.git
cd Clash-OPNsense-RU
sh install.sh
```

Удаление при установке из исходников:

```sh
sh uninstall.sh          # сохраняет /usr/local/etc/mihomo/config.yaml
sh uninstall.sh --purge  # полное удаление вместе с конфигом и логами
```

---

## Быстрая настройка после установки (PBR + Unbound)

Подробная шпаргалка также встроена прямо во вкладку **Setup Guide** в веб-интерфейсе плагина:

1. **Настройте подписку** во вкладке `Configuration` (блок `proxy-providers`), нажмите **Validate & Save**, затем включите сервис во вкладке `Settings` и нажмите **Save & Apply**.
2. **Назначьте TUN-интерфейс:** `Interfaces → Assignments` → добавьте `tun_3000` (например, `MIHOMO`), включите интерфейс, тип IPv4 оставьте **None**.
3. **Создайте Gateway:** `System → Gateways → Configuration` → интерфейс `MIHOMO`, IP шлюза `10.198.0.2`. **Обязательно включите «Disable Gateway Monitoring» (`dpinger`)**, иначе OPNsense пометит шлюз Offline.
4. **Outbound NAT + PBR:**
   - В `Firewall → NAT → Outbound` (Hybrid/Manual) добавьте правило на интерфейс `MIHOMO` для вашей LAN-подсети.
   - В `Firewall → Rules → LAN` добавьте Pass-правило для нужных хостов/алиасов со шлюзом `MIHOMO`.
   - *Примечание:* в режиме `tun2socks` Mihomo видит источником `127.0.0.1`, поэтому разделение по клиентам/VLAN делается через PBR-правила OPNsense. Для PPPoE рекомендуется `MTU 1492` и MSS Clamping.
5. **Unbound DNS:** убедитесь, что в `Services → Unbound DNS → Query Forwarding / DNS over TLS` нет глобального форвардинга для корневой зоны `.`. Стартовый шаблон использует `redir-host` + `sniffer` (совместим с DNSSEC и кэшем Unbound). Если перейдёте на `fake-ip` (`198.18.0.0/15`), отключите DNSSEC в Unbound и добавьте статический маршрут `198.18.0.0/15 → шлюз MIHOMO`.

---

## Сборка как FreeBSD `.pkg` (для дерева `opnsense/plugins`)

Репозиторий следует стандартной структуре плагинов OPNsense (`src/`, `Makefile`, `pkg-descr`). Для сборки пакета в окружении `opnsense/plugins` поместите репозиторий в `net/mihomo` и выполните:

```sh
make package
```
