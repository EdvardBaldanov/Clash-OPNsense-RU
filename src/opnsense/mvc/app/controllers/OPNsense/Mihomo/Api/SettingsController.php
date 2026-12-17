<?php

/*
 * Copyright (C) 2026 os-mihomo contributors
 * All rights reserved.
 */

namespace OPNsense\Mihomo\Api;

use OPNsense\Base\ApiMutableModelControllerBase;
use OPNsense\Core\Backend;

class SettingsController extends ApiMutableModelControllerBase
{
    protected static $internalModelName = 'mihomo';
    protected static $internalModelClass = 'OPNsense\Mihomo\Mihomo';

    /**
     * Read current Mihomo config.yaml content.
     */
    public function getConfigAction()
    {
        $configFile = '/usr/local/etc/mihomo/config.yaml';
        if (!file_exists($configFile)) {
            return ['status' => 'missing', 'content' => ''];
        }
        $content = file_get_contents($configFile);
        return [
            'status' => 'ok',
            'content' => $content !== false ? $content : ''
        ];
    }

    /**
     * Validate with `mihomo -t` and atomically save config.yaml.
     */
    public function setConfigAction()
    {
        if (!$this->request->isPost()) {
            return ['status' => 'error', 'message' => 'POST required'];
        }

        $content = $this->request->getPost('content');
        if (!is_string($content) || trim($content) === '') {
            return ['status' => 'error', 'message' => 'Configuration content cannot be empty'];
        }

        $tmpFile = '/tmp/mihomo_config_candidate.yaml';
        if (file_put_contents($tmpFile, $content) === false) {
            return ['status' => 'error', 'message' => 'Failed to write temporary configuration file'];
        }
        @chmod($tmpFile, 0600);

        $backend = new Backend();
        $raw = trim($backend->configdRun('mihomo saveconfig'));
        $decoded = json_decode($raw, true);
        if (is_array($decoded)) {
            return $decoded;
        }

        return ['status' => 'error', 'message' => $raw ?: 'Unknown validation error'];
    }

    /**
     * Load the default RU-friendly config.yaml template (returns text for editor preview).
     */
    public function defaultConfigAction()
    {
        $sample = '/usr/local/etc/mihomo/config.yaml.sample';
        if (!file_exists($sample)) {
            return ['status' => 'error', 'message' => 'Default template not found'];
        }
        return [
            'status' => 'ok',
            'content' => (string)file_get_contents($sample)
        ];
    }
}
