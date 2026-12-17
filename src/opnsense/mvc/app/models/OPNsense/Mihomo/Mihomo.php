<?php

/*
 * Copyright (C) 2026 os-mihomo contributors
 * All rights reserved.
 *
 * Redistribution and use in source and binary forms, with or without
 * modification, are permitted provided that the following conditions are met:
 *
 * 1. Redistributions of source code must retain the above copyright notice,
 *    this list of conditions and the following disclaimer.
 *
 * 2. Redistributions in binary form must reproduce the above copyright
 *    notice, this list of conditions and the following disclaimer in the
 *    documentation and/or other materials provided with the distribution.
 */

namespace OPNsense\Mihomo;

use OPNsense\Base\BaseModel;

class Mihomo extends BaseModel
{
    /**
     * Ensure an API secret is always generated if left empty.
     */
    public function performValidation($validateFullModel = false)
    {
        if (empty((string)$this->general->secret)) {
            $this->general->secret = bin2hex(random_bytes(16));
        }

        return parent::performValidation($validateFullModel);
    }
}
