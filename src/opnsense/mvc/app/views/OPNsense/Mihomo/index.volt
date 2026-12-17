<style>
    .mihomo-status-bar {
        display: flex;
        flex-wrap: wrap;
        gap: 10px;
        align-items: center;
        justify-content: space-between;
        padding: 12px 15px;
    }
    .mihomo-badges {
        display: flex;
        flex-wrap: wrap;
        gap: 8px;
        align-items: center;
    }
    .mihomo-badge {
        display: inline-flex;
        align-items: center;
        gap: 6px;
        padding: 5px 10px;
        border-radius: 4px;
        font-size: 12px;
        font-weight: 600;
    }
    .mihomo-editor {
        font-family: ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace;
        font-size: 13px;
        line-height: 1.45;
        width: 100%;
        max-width: none !important;
        tab-size: 2;
    }
    .mihomo-guide h4 {
        margin-top: 16px;
        font-weight: 600;
    }
    .mihomo-guide pre {
        margin-top: 6px;
    }
</style>

<div class="content-box __mb">
    <div class="mihomo-status-bar">
        <div class="mihomo-badges">
            <span id="badge-mihomo" class="mihomo-badge label label-default">
                <i class="fa fa-circle-o-notch fa-spin"></i> <span data-i18n="mihomo_core">Mihomo Core</span>: ...
            </span>
            <span id="badge-tun" class="mihomo-badge label label-default">
                <i class="fa fa-exchange"></i> <span data-i18n="tun_service">TUN Tunnel</span>: ...
            </span>
            <span id="badge-unbound" class="mihomo-badge label label-default">
                <i class="fa fa-globe"></i> <span data-i18n="unbound_dns">Unbound Forward</span>: ...
            </span>
            <span id="badge-version" class="mihomo-badge label label-info">
                <i class="fa fa-tag"></i> v...
            </span>
        </div>
        <div class="btn-toolbar" role="toolbar">
            <div class="btn-group btn-group-sm" style="margin-right: 8px;">
                <button type="button" class="btn btn-default mihomo-lang-btn" data-lang="en">EN</button>
                <button type="button" class="btn btn-default mihomo-lang-btn" data-lang="ru">RU</button>
            </div>
            <button type="button" id="btn-start" class="btn btn-success btn-sm">
                <i class="fa fa-play"></i> <span data-i18n="start">{{ lang._('Start') }}</span>
            </button>
            <button type="button" id="btn-stop" class="btn btn-danger btn-sm">
                <i class="fa fa-stop"></i> <span data-i18n="stop">{{ lang._('Stop') }}</span>
            </button>
            <button type="button" id="btn-restart" class="btn btn-warning btn-sm">
                <i class="fa fa-refresh"></i> <span data-i18n="restart">{{ lang._('Restart') }}</span>
            </button>
            <button type="button" id="btn-dashboard" class="btn btn-primary btn-sm">
                <i class="fa fa-external-link"></i> <span data-i18n="dashboard">{{ lang._('Dashboard') }}</span>
            </button>
            <button type="button" id="btn-update-core" class="btn btn-default btn-sm">
                <i class="fa fa-cloud-download"></i> <span data-i18n="update_core">{{ lang._('Update Core') }}</span>
            </button>
        </div>
    </div>
    <div id="mihomo-alert" style="display:none; margin: 0 15px 15px 15px;" class="alert"></div>
    <div id="unbound-warning" style="display:none; margin: 0 15px 15px 15px;" class="alert alert-warning"></div>
</div>

<ul class="nav nav-tabs" data-tabs="tabs" id="maintabs">
    <li class="active"><a data-toggle="tab" href="#tab-settings"><i class="fa fa-sliders"></i> <span data-i18n="tab_settings">{{ lang._('Settings') }}</span></a></li>
    <li><a data-toggle="tab" href="#tab-config"><i class="fa fa-file-code-o"></i> <span data-i18n="tab_config">{{ lang._('Configuration') }}</span></a></li>
    <li><a data-toggle="tab" href="#tab-logs"><i class="fa fa-list-alt"></i> <span data-i18n="tab_logs">{{ lang._('Logs') }}</span></a></li>
    <li><a data-toggle="tab" href="#tab-guide"><i class="fa fa-book"></i> <span data-i18n="tab_guide">{{ lang._('Setup Guide') }}</span></a></li>
</ul>

<div class="tab-content content-box">
    <!-- Tab 1: Settings -->
    <div id="tab-settings" class="tab-pane fade in active">
        <div class="content-box" style="padding-bottom: 1.5em;">
            {{ partial("layout_partials/base_form", ['fields': generalForm, 'id': 'frm_general_settings']) }}
            <div class="col-md-12" style="padding: 15px;">
                <button class="btn btn-primary" id="btn-save-settings" type="button">
                    <i id="btn-save-settings-icon" class="fa fa-save"></i>
                    <span data-i18n="save_apply">{{ lang._('Save & Apply') }}</span>
                </button>
            </div>
        </div>
    </div>

    <!-- Tab 2: Configuration -->
    <div id="tab-config" class="tab-pane fade">
        <div style="padding: 15px;">
            <div class="alert alert-info" data-i18n="config_sync_note">
                System keys (<code>mixed-port</code>, <code>dns.listen</code>, <code>external-controller</code>, <code>secret</code>, <code>tun.enable</code>) are automatically synchronized from the Settings tab on apply/restart. Subscriptions are configured natively via <code>proxy-providers</code> (Clash YAML, Base64, VLESS/VMess/Hy2/TUIC/SS/Trojan).
            </div>
            <div class="form-group">
                <textarea id="mihomo-config-editor" class="form-control mihomo-editor" rows="24" spellcheck="false"></textarea>
            </div>
            <div class="btn-toolbar">
                <button type="button" id="btn-save-config" class="btn btn-primary">
                    <i class="fa fa-check"></i> <span data-i18n="validate_save">{{ lang._('Validate & Save config.yaml') }}</span>
                </button>
                <button type="button" id="btn-reload-config" class="btn btn-default">
                    <i class="fa fa-refresh"></i> <span data-i18n="reload_editor">{{ lang._('Reload from disk') }}</span>
                </button>
                <button type="button" id="btn-load-template" class="btn btn-warning pull-right">
                    <i class="fa fa-magic"></i> <span data-i18n="load_template">{{ lang._('Load RU Starter Template') }}</span>
                </button>
            </div>
        </div>
    </div>

    <!-- Tab 3: Logs -->
    <div id="tab-logs" class="tab-pane fade">
        <div style="padding: 15px;">
            <div class="form-inline" style="margin-bottom: 10px;">
                <select id="log-target" class="form-control input-sm" style="margin-right: 8px;">
                    <option value="mihomo">Mihomo (/var/log/mihomo.log)</option>
                    <option value="tun">TUN2SOCKS (/var/log/mihomo_tun.log)</option>
                </select>
                <button type="button" id="btn-refresh-logs" class="btn btn-default btn-sm">
                    <i class="fa fa-refresh"></i> <span data-i18n="refresh">{{ lang._('Refresh') }}</span>
                </button>
                <button type="button" id="btn-clear-logs" class="btn btn-danger btn-sm">
                    <i class="fa fa-trash"></i> <span data-i18n="clear_logs">{{ lang._('Clear Logs') }}</span>
                </button>
                <label style="margin-left: 12px; font-weight: normal;">
                    <input type="checkbox" id="chk-autoscroll" checked> <span data-i18n="autoscroll">{{ lang._('Auto-refresh (5s)') }}</span>
                </label>
            </div>
            <textarea id="mihomo-log-viewer" class="form-control mihomo-editor" rows="22" readonly></textarea>
        </div>
    </div>

    <!-- Tab 4: Setup Guide -->
    <div id="tab-guide" class="tab-pane fade">
        <div class="mihomo-guide" style="padding: 15px 20px;">
            <div id="guide-en">
                <h4>1. Assign TUN Interface</h4>
                <p>After starting Mihomo with <code>tun_mode = tun2socks</code>, go to <b>Interfaces &rarr; Assignments</b>, add <code>tun_3000</code> (e.g. name it <code>MIHOMO</code>), enable it, and set IPv4 Configuration Type to <b>None</b> (address is managed by <code>hev-socks5-tunnel</code>).</p>

                <h4>2. Create Gateway (Disable Monitoring!)</h4>
                <p>Go to <b>System &rarr; Gateways &rarr; Configuration</b> and add a gateway on the <code>MIHOMO</code> interface with IP <code>10.198.0.2</code> (or dynamic peer). <b>Important:</b> check <b>Disable Gateway Monitoring</b> (<code>dpinger</code>), otherwise OPNsense will mark the gateway Offline and bypass your PBR rules.</p>

                <h4>3. Policy-Based Routing (Firewall Rules &amp; NAT)</h4>
                <ul>
                    <li>In <b>Firewall &rarr; NAT &rarr; Outbound</b> (Hybrid or Manual mode), add a rule on interface <code>MIHOMO</code> translating your LAN subnet to <code>MIHOMO address</code>.</li>
                    <li>In <b>Firewall &rarr; Rules &rarr; LAN</b>, create a Pass rule for target hosts/aliases and select the <code>MIHOMO</code> gateway.</li>
                    <li><b>Note on <code>SRC-IP-CIDR</code>:</b> in <code>tun2socks</code> mode, Mihomo sees source IP <code>127.0.0.1</code>. Split traffic per client/VLAN using OPNsense Firewall PBR rules.</li>
                    <li><b>PPPoE links:</b> set TUN MTU to <code>1492</code> and enable MSS Clamping on WAN/MIHOMO if HTTPS sites stall.</li>
                </ul>

                <h4>4. Unbound DNS Integration</h4>
                <ul>
                    <li>When <b>Forward Unbound DNS to Mihomo</b> is enabled, the plugin manages <code>/usr/local/etc/unbound.opnsense.d/mihomo_forward.conf</code> and validates it via <code>configctl unbound check</code>.</li>
                    <li>Disable conflicting global <code>Query Forwarding</code> / <code>DNS over TLS</code> for <code>.</code> in Unbound GUI so there is no duplicate <code>forward-zone: "."</code>.</li>
                    <li>Default template uses <code>redir-host</code> + <code>sniffer</code> (compatible with Unbound DNSSEC and caching). If you switch to <code>fake-ip</code> (<code>198.18.0.0/15</code>), disable DNSSEC in Unbound and add a static route for <code>198.18.0.0/15</code> via the <code>MIHOMO</code> gateway.</li>
                </ul>
            </div>

            <div id="guide-ru" style="display:none;">
                <h4>1. Назначение интерфейса TUN</h4>
                <p>После запуска Mihomo в режиме <code>tun2socks</code> перейдите в <b>Интерфейсы &rarr; Назначения (Interfaces &rarr; Assignments)</b>, добавьте <code>tun_3000</code> (например, <code>MIHOMO</code>), включите интерфейс и выберите тип IPv4 <b>Нет (None)</b> — адрес задаётся автоматически через <code>hev-socks5-tunnel</code>.</p>

                <h4>2. Создание шлюза (обязательно отключите мониторинг!)</h4>
                <p>Перейдите в <b>Система &rarr; Шлюзы &rarr; Конфигурация</b> и добавьте шлюз на интерфейсе <code>MIHOMO</code> с адресом <code>10.198.0.2</code>. <b>Важно:</b> включите галочку <b>Отключить мониторинг шлюза (Disable Gateway Monitoring / dpinger)</b>, иначе OPNsense пометит шлюз как Offline и отключит PBR-правила.</p>

                <h4>3. Маршрутизация (PBR и Outbound NAT)</h4>
                <ul>
                    <li>В <b>Брандмауэр &rarr; NAT &rarr; Исходящий (Hybrid / Manual)</b> добавьте правило для интерфейса <code>MIHOMO</code> (источник: ваша LAN-подсеть, трансляция: <code>MIHOMO address</code>).</li>
                    <li>В <b>Брандмауэр &rarr; Правила &rarr; LAN</b> создайте разрешающее правило для нужных клиентов/алиасов и укажите шлюз <code>MIHOMO</code>.</li>
                    <li><b>Про <code>SRC-IP-CIDR</code>:</b> в режиме <code>tun2socks</code> Mihomo видит источником всех подключений <code>127.0.0.1</code> — разделение по устройствам и VLAN делается именно через PBR-правила OPNsense.</li>
                    <li><b>Для PPPoE:</b> ставьте TUN MTU <code>1492</code> и включите MSS Clamping, чтобы не зависали HTTPS-сайты из-за PMTU.</li>
                </ul>

                <h4>4. Интеграция с Unbound DNS</h4>
                <ul>
                    <li>При включённой опции <b>Перенаправлять Unbound DNS в Mihomo</b> плагин автоматически создаёт <code>/usr/local/etc/unbound.opnsense.d/mihomo_forward.conf</code> при старте и удаляет при остановке (с проверкой <code>configctl unbound check</code> и автооткатом при ошибке).</li>
                    <li>Отключите глобальный <code>Query Forwarding</code> / <code>DNS over TLS</code> для корневой зоны <code>.</code> в настройках Unbound, чтобы избежать дублирования <code>forward-zone: "."</code>.</li>
                    <li>Стартовый шаблон использует <code>redir-host</code> + <code>sniffer</code> (дружит с DNSSEC и кэшем Unbound). Если перейдёте на <code>fake-ip</code> (<code>198.18.0.0/15</code>) — отключите DNSSEC в Unbound и добавьте статический маршрут <code>198.18.0.0/15 &rarr; шлюз MIHOMO</code>.</li>
                </ul>
            </div>
        </div>
    </div>
</div>

<script>
(function() {
    const I18N = {
        en: {
            mihomo_core: 'Mihomo Core',
            tun_service: 'TUN Tunnel',
            unbound_dns: 'Unbound Forward',
            start: 'Start',
            stop: 'Stop',
            restart: 'Restart',
            dashboard: 'Dashboard',
            update_core: 'Update Core',
            tab_settings: 'Settings',
            tab_config: 'Configuration',
            tab_logs: 'Logs',
            tab_guide: 'Setup Guide',
            save_apply: 'Save & Apply',
            validate_save: 'Validate & Save config.yaml',
            reload_editor: 'Reload from disk',
            load_template: 'Load RU Starter Template',
            refresh: 'Refresh',
            clear_logs: 'Clear Logs',
            autoscroll: 'Auto-refresh (5s)',
            config_sync_note: 'System keys (<code>mixed-port</code>, <code>dns.listen</code>, <code>external-controller</code>, <code>secret</code>, <code>tun.enable</code>) are automatically synchronized from the Settings tab on apply/restart. Subscriptions are configured natively via <code>proxy-providers</code> (Clash YAML, Base64, VLESS/VMess/Hy2/TUIC/SS/Trojan).',
            running: 'Running',
            stopped: 'Stopped',
            disabled: 'Disabled',
            active: 'Active',
            inactive: 'Inactive',
            saved_applied: 'Settings saved and applied.',
            config_saved: 'config.yaml validated and saved. Restart Mihomo to apply.',
            updating_core: 'Downloading latest official MetaCubeX/mihomo release...'
        },
        ru: {
            mihomo_core: 'Ядро Mihomo',
            tun_service: 'TUN-туннель',
            unbound_dns: 'Unbound DNS',
            start: 'Запустить',
            stop: 'Остановить',
            restart: 'Перезапустить',
            dashboard: 'Панель управления',
            update_core: 'Обновить ядро',
            tab_settings: 'Настройки',
            tab_config: 'Конфигурация',
            tab_logs: 'Журнал',
            tab_guide: 'Инструкция PBR',
            save_apply: 'Сохранить и применить',
            validate_save: 'Проверить и сохранить config.yaml',
            reload_editor: 'Перечитать с диска',
            load_template: 'Загрузить стартовый RU-шаблон',
            refresh: 'Обновить',
            clear_logs: 'Очистить журнал',
            autoscroll: 'Автообновление (5с)',
            config_sync_note: 'Системные ключи (<code>mixed-port</code>, <code>dns.listen</code>, <code>external-controller</code>, <code>secret</code>, <code>tun.enable</code>) автоматически синхронизируются со вкладкой «Настройки» при применении/перезапуске. Подписки задаются нативно через <code>proxy-providers</code> (Clash YAML, Base64, VLESS/VMess/Hy2/TUIC/SS/Trojan).',
            running: 'Запущен',
            stopped: 'Остановлен',
            disabled: 'Отключён',
            active: 'Активен',
            inactive: 'Неактивен',
            saved_applied: 'Настройки сохранены и применены.',
            config_saved: 'config.yaml проверен (mihomo -t) и сохранён. Перезапустите Mihomo для применения.',
            updating_core: 'Скачивание последнего официального релиза MetaCubeX/mihomo...'
        }
    };

    const FORM_LABELS_RU = {
        'mihomo.general.enabled': 'Включить Mihomo',
        'mihomo.general.tun_mode': 'Режим TUN-транспорта',
        'mihomo.general.tun_device': 'Имя интерфейса TUN',
        'mihomo.general.tun_address': 'IPv4-адрес TUN',
        'mihomo.general.tun_netmask': 'Маска подсети TUN (CIDR)',
        'mihomo.general.tun_mtu': 'MTU интерфейса TUN',
        'mihomo.general.mixed_port': 'Порт Mixed Proxy (HTTP + SOCKS5)',
        'mihomo.general.dns_enable': 'Включить DNS-сервер Mihomo',
        'mihomo.general.dns_port': 'Порт DNS Mihomo',
        'mihomo.general.unbound_forward': 'Перенаправлять Unbound DNS в Mihomo',
        'mihomo.general.controller_listen': 'Адрес External Controller',
        'mihomo.general.secret': 'Секретный ключ API',
        'mihomo.general.external_ui_url': 'URL автозагрузки Dashboard UI',
        'mihomo.general.log_level': 'Уровень логирования'
    };

    let currentLang = localStorage.getItem('mihomo_ui_lang') || '{{ uiLang }}';
    if (currentLang !== 'ru' && currentLang !== 'en') currentLang = 'en';

    const originalLabelsEn = {};

    function t(key) {
        return (I18N[currentLang] && I18N[currentLang][key]) || I18N.en[key] || key;
    }

    function applyLanguage(lang) {
        currentLang = lang;
        localStorage.setItem('mihomo_ui_lang', lang);

        $('.mihomo-lang-btn').removeClass('btn-primary').addClass('btn-default');
        $('.mihomo-lang-btn[data-lang="' + lang + '"]').removeClass('btn-default').addClass('btn-primary');

        $('[data-i18n]').each(function() {
            const key = $(this).data('i18n');
            if (key === 'config_sync_note') {
                $(this).html(t(key));
            } else {
                $(this).text(t(key));
            }
        });

        // Translate form labels without touching OPNsense.mo
        Object.keys(FORM_LABELS_RU).forEach(function(id) {
            const row = $('#row_' + id.replace(/\./g, '\\.'));
            const labelEl = row.find('td:first label, td:first span.control-label').first();
            if (!labelEl.length) return;
            if (!originalLabelsEn[id]) {
                originalLabelsEn[id] = labelEl.text();
            }
            labelEl.text(lang === 'ru' ? FORM_LABELS_RU[id] : originalLabelsEn[id]);
        });

        $('#guide-en').toggle(lang === 'en');
        $('#guide-ru').toggle(lang === 'ru');
    }

    function showAlert(type, msg) {
        const el = $('#mihomo-alert');
        el.removeClass('alert-success alert-danger alert-info alert-warning')
          .addClass('alert-' + type)
          .text(msg)
          .show();
    }

    function setBadge(id, cls, icon, labelKey, stateKey) {
        const el = $('#' + id);
        el.removeClass('label-default label-success label-danger label-warning label-info')
          .addClass('label-' + cls);
        el.html('<i class="fa fa-' + icon + '"></i> <span data-i18n="' + labelKey + '">' + t(labelKey) + '</span>: ' + t(stateKey));
    }

    function refreshStatus() {
        ajaxGet('/api/mihomo/service/status', {}, function(data) {
            if (!data) return;
            setBadge('badge-mihomo', data.mihomo === 'running' ? 'success' : 'danger',
                data.mihomo === 'running' ? 'check-circle' : 'times-circle', 'mihomo_core',
                data.mihomo === 'running' ? 'running' : 'stopped');

            if (data.tun_mode === 'tun2socks') {
                setBadge('badge-tun', data.tun === 'running' ? 'success' : 'danger',
                    'exchange', 'tun_service', data.tun === 'running' ? 'running' : 'stopped');
            } else {
                setBadge('badge-tun', 'default', 'exchange', 'tun_service', 'disabled');
            }

            setBadge('badge-unbound', data.unbound_forward === 'active' ? 'success' : 'default',
                'globe', 'unbound_dns', data.unbound_forward === 'active' ? 'active' : 'inactive');

            if (data.unbound_warning) {
                $('#unbound-warning').text(data.unbound_warning).show();
            } else {
                $('#unbound-warning').hide();
            }
        });
    }

    function refreshCoreInfo() {
        ajaxGet('/api/mihomo/service/coreInfo', {}, function(data) {
            if (data && data.mihomo_version) {
                $('#badge-version').html('<i class="fa fa-tag"></i> ' + $('<div>').text(data.mihomo_version).html());
            }
        });
    }

    function loadConfigEditor() {
        ajaxGet('/api/mihomo/settings/getConfig', {}, function(data) {
            if (data && typeof data.content === 'string') {
                $('#mihomo-config-editor').val(data.content);
            }
        });
    }

    function loadLogs() {
        const target = $('#log-target').val() || 'mihomo';
        ajaxGet('/api/mihomo/service/logs/' + target, {}, function(data) {
            if (data && typeof data.content === 'string') {
                const viewer = $('#mihomo-log-viewer');
                viewer.val(data.content);
                viewer.scrollTop(viewer[0].scrollHeight);
            }
        });
    }

    $(document).ready(function() {
        const data_get_map = {'frm_general_settings': '/api/mihomo/settings/get'};
        mapDataToFormUI(data_get_map).done(function() {
            formatTokenizersUI();
            $('.selectpicker').selectpicker('refresh');
            applyLanguage(currentLang);
        });

        refreshStatus();
        refreshCoreInfo();
        loadConfigEditor();
        loadLogs();

        setInterval(function() {
            refreshStatus();
            if ($('#chk-autoscroll').is(':checked') && $('#tab-logs').hasClass('active')) {
                loadLogs();
            }
        }, 5000);

        $('.mihomo-lang-btn').on('click', function() {
            applyLanguage($(this).data('lang'));
            refreshStatus();
        });

        $('#btn-save-settings').on('click', function() {
            const btn = $(this);
            btn.prop('disabled', true);
            saveFormToEndpoint('/api/mihomo/settings/set', 'frm_general_settings', function() {
                ajaxCall('/api/mihomo/service/reconfigure', {}, function(data) {
                    btn.prop('disabled', false);
                    if (data && data.status === 'ok') {
                        showAlert('success', t('saved_applied'));
                        mapDataToFormUI(data_get_map);
                        loadConfigEditor();
                    } else {
                        showAlert('danger', (data && data.message) || 'Reconfigure failed');
                    }
                    refreshStatus();
                });
            }, true, function() {
                btn.prop('disabled', false);
            });
        });

        $('#btn-start').on('click', function() {
            ajaxCall('/api/mihomo/service/start', {}, function() {
                refreshStatus();
                loadLogs();
            });
        });

        $('#btn-stop').on('click', function() {
            ajaxCall('/api/mihomo/service/stop', {}, function() {
                refreshStatus();
            });
        });

        $('#btn-restart').on('click', function() {
            ajaxCall('/api/mihomo/service/restart', {}, function() {
                refreshStatus();
                loadLogs();
            });
        });

        $('#btn-dashboard').on('click', function() {
            const listen = $('#mihomo\\.general\\.controller_listen').val() || '0.0.0.0:9090';
            const secret = $('#mihomo\\.general\\.secret').val() || '';
            const port = listen.split(':').pop() || '9090';
            const host = window.location.hostname;
            const url = 'http://' + host + ':' + port + '/ui/?hostname=' + encodeURIComponent(host) +
                        '&port=' + encodeURIComponent(port) +
                        (secret ? '&secret=' + encodeURIComponent(secret) : '');
            window.open(url, '_blank', 'noopener');
        });

        $('#btn-update-core').on('click', function() {
            const btn = $(this);
            btn.prop('disabled', true);
            showAlert('info', t('updating_core'));
            ajaxCall('/api/mihomo/service/updateCore', {}, function(data) {
                btn.prop('disabled', false);
                if (data && data.status === 'ok') {
                    showAlert('success', data.message || 'Core updated');
                    refreshCoreInfo();
                    refreshStatus();
                } else {
                    showAlert('danger', (data && data.message) || 'Update failed');
                }
            });
        });

        $('#btn-save-config').on('click', function() {
            const btn = $(this);
            btn.prop('disabled', true);
            ajaxCall('/api/mihomo/settings/setConfig', {content: $('#mihomo-config-editor').val()}, function(data) {
                btn.prop('disabled', false);
                if (data && data.status === 'ok') {
                    showAlert('success', t('config_saved'));
                } else {
                    showAlert('danger', (data && data.message) || 'Validation failed');
                }
            });
        });

        $('#btn-reload-config').on('click', loadConfigEditor);

        $('#btn-load-template').on('click', function() {
            ajaxGet('/api/mihomo/settings/defaultConfig', {}, function(data) {
                if (data && data.status === 'ok') {
                    $('#mihomo-config-editor').val(data.content);
                }
            });
        });

        $('#log-target, #btn-refresh-logs').on('change click', loadLogs);

        $('#btn-clear-logs').on('click', function() {
            const target = $('#log-target').val() || 'mihomo';
            ajaxCall('/api/mihomo/service/clearLogs/' + target, {}, function() {
                loadLogs();
            });
        });
    });
})();
</script>
