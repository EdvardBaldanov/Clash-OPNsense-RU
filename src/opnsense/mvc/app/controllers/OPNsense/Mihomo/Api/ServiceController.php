<?php

/*
 * Copyright (C) 2026 os-mihomo contributors
 * All rights reserved.
 */

namespace OPNsense\Mihomo\Api;

use OPNsense\Base\ApiMutableServiceControllerBase;
use OPNsense\Core\Backend;
use OPNsense\Mihomo\Mihomo;

class ServiceController extends ApiMutableServiceControllerBase
{
    protected static $internalServiceClass = '\OPNsense\Mihomo\Mihomo';
    protected static $internalServiceTemplate = 'OPNsense/Mihomo';
    protected static $internalServiceEnabled = 'general.enabled';
    protected static $internalServiceName = 'mihomo';

    /**
     * Detailed JSON status for mihomo, tun2socks, TUN interface, and Unbound drop-in.
     */
    public function statusAction()
    {
        $backend = new Backend();
        $raw = trim($backend->configdRun('mihomo statusjson'));
        $data = json_decode($raw, true);
        if (is_array($data)) {
            return $data;
        }
        return [
            'status' => 'stopped',
            'mihomo' => 'stopped',
            'tun' => 'stopped',
            'unbound_forward' => 'inactive',
            'unbound_warning' => ''
        ];
    }

    /**
     * Re-render OPNsense templates, sync config.yaml & Unbound drop-in, and apply service state.
     */
    public function reconfigureAction()
    {
        if (!$this->request->isPost()) {
            return ['status' => 'failed', 'message' => 'POST required'];
        }

        $this->sessionClose();
        try {
            $backend = new Backend();
            $mdl = new Mihomo();

            // Ensure secret is populated before rendering templates
            if (empty((string)$mdl->general->secret)) {
                $mdl->general->secret = bin2hex(random_bytes(16));
                $mdl->serializeToConfig();
                \OPNsense\Core\Config::getInstance()->save();
            }

            $backend->configdRun('template reload OPNsense/Mihomo');
            $syncRaw = trim((string)$backend->configdRun('mihomo sync'));
            $syncRes = json_decode($syncRaw, true);

            if ((string)$mdl->general->enabled === '1') {
                $backend->configdRun('mihomo restart');
            } else {
                $backend->configdRun('mihomo stop');
            }

            return [
                'status' => 'ok',
                'sync' => is_array($syncRes) ? $syncRes : ['raw' => $syncRaw]
            ];
        } catch (\Throwable $e) {
            return ['status' => 'failed', 'message' => $e->getMessage()];
        }
    }

    public function startAction()
    {
        if (!$this->request->isPost()) {
            return ['status' => 'failed'];
        }
        $this->sessionClose();
        $backend = new Backend();
        $backend->configdRun('template reload OPNsense/Mihomo');
        $backend->configdRun('mihomo sync');
        $response = trim($backend->configdRun('mihomo start'));
        return ['response' => $response];
    }

    public function stopAction()
    {
        if (!$this->request->isPost()) {
            return ['status' => 'failed'];
        }
        $this->sessionClose();
        $backend = new Backend();
        $response = trim($backend->configdRun('mihomo stop'));
        return ['response' => $response];
    }

    public function restartAction()
    {
        if (!$this->request->isPost()) {
            return ['status' => 'failed'];
        }
        $this->sessionClose();
        $backend = new Backend();
        $backend->configdRun('template reload OPNsense/Mihomo');
        $backend->configdRun('mihomo sync');
        $response = trim($backend->configdRun('mihomo restart'));
        return ['response' => $response];
    }

    /**
     * Return last 200 lines of mihomo or tun2socks log.
     */
    public function logsAction($target = 'mihomo')
    {
        $safeTarget = ($target === 'tun') ? 'tun' : 'mihomo';
        $backend = new Backend();
        $content = $backend->configdpRun('mihomo logs', [$safeTarget]);
        return [
            'status' => 'ok',
            'target' => $safeTarget,
            'content' => $content !== null ? $content : ''
        ];
    }

    /**
     * Clear mihomo or tun2socks log file.
     */
    public function clearLogsAction($target = 'mihomo')
    {
        if (!$this->request->isPost()) {
            return ['status' => 'error', 'message' => 'POST required'];
        }
        $safeTarget = ($target === 'tun') ? 'tun' : 'mihomo';
        $backend = new Backend();
        $backend->configdpRun('mihomo clearlogs', [$safeTarget]);
        return ['status' => 'ok'];
    }

    /**
     * Return installed binary versions and system architecture.
     */
    public function coreInfoAction()
    {
        $backend = new Backend();
        $raw = trim($backend->configdRun('mihomo coreinfo'));
        $decoded = json_decode($raw, true);
        return is_array($decoded) ? $decoded : ['status' => 'error', 'raw' => $raw];
    }

    /**
     * Download and install latest official MetaCubeX/mihomo FreeBSD release.
     */
    public function updateCoreAction()
    {
        if (!$this->request->isPost()) {
            return ['status' => 'error', 'message' => 'POST required'];
        }
        $this->sessionClose();
        $backend = new Backend();
        $raw = trim($backend->configdRun('mihomo updatecore'));
        $decoded = json_decode($raw, true);
        return is_array($decoded) ? $decoded : ['status' => 'error', 'message' => $raw];
    }
}
