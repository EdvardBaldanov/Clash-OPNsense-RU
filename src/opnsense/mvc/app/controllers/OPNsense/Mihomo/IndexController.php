<?php

/*
 * Copyright (C) 2026 os-mihomo contributors
 * All rights reserved.
 */

namespace OPNsense\Mihomo;

use OPNsense\Base\IndexController as BaseIndexController;
use OPNsense\Core\Config;

class IndexController extends BaseIndexController
{
    public function indexAction()
    {
        $this->view->generalForm = $this->getForm('general');
        $sysLang = (string)(Config::getInstance()->object()->system->language ?? 'en_US');
        $this->view->uiLang = (stripos($sysLang, 'ru') === 0) ? 'ru' : 'en';
        $this->view->pick('OPNsense/Mihomo/index');
    }
}
