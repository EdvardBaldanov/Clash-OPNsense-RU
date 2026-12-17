<?php

/*
 * Copyright (C) 2026 os-mihomo contributors
 * All rights reserved.
 */

function mihomo_enabled()
{
    $mdl = new \OPNsense\Mihomo\Mihomo();
    return (string)$mdl->general->enabled === '1';
}

function mihomo_services()
{
    $services = [];
    if (mihomo_enabled()) {
        $services[] = [
            'description' => gettext('Mihomo Proxy'),
            'configd' => [
                'restart' => ['mihomo restart'],
                'start' => ['mihomo start'],
                'stop' => ['mihomo stop'],
            ],
            'name' => 'mihomo',
            'pidfile' => '/var/run/mihomo.pid',
        ];
    }
    return $services;
}

function mihomo_configure()
{
    return [
        'bootup' => ['mihomo_bootup'],
        'newwanip' => ['mihomo_newwanip'],
    ];
}

function mihomo_bootup()
{
    if (mihomo_enabled()) {
        mwexecf('/usr/local/sbin/configctl template reload OPNsense/Mihomo');
        mwexecf('/usr/local/etc/rc.d/mihomo onerestart');
    }
}

function mihomo_newwanip()
{
    if (mihomo_enabled()) {
        mwexecf('/usr/local/etc/rc.d/mihomo onerestart');
    }
}

function mihomo_syslog()
{
    return [
        'mihomo' => [
            'facility' => ['mihomo', 'mihomo_tun'],
        ],
    ];
}
