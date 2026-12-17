#!/usr/local/bin/python3
"""
OPNsense os-mihomo backend controller.
Handles config.yaml system-key synchronization, Unbound drop-in management
(in /usr/local/etc/unbound.opnsense.d/), validation via `mihomo -t`, logs,
status reporting, and official MetaCubeX/mihomo binary updates.
"""

import glob
import gzip
import hashlib
import json
import os
import platform
import re
import shutil
import subprocess
import sys
import tempfile
import urllib.request

try:
    import yaml
    HAS_YAML = True
except ImportError:
    HAS_YAML = False

CONF_DIR = "/usr/local/etc/mihomo"
CONFIG_FILE = os.path.join(CONF_DIR, "config.yaml")
SAMPLE_FILE = os.path.join(CONF_DIR, "config.yaml.sample")
SETTINGS_FILE = os.path.join(CONF_DIR, "settings.json")
CANDIDATE_FILE = "/tmp/mihomo_config_candidate.yaml"

MIHOMO_BIN = "/usr/local/bin/mihomo"
HEV_BIN = "/usr/local/bin/hev-socks5-tunnel"
TUN2SOCKS_BIN = "/usr/local/bin/tun2socks"

UNBOUND_DROPIN_DIR = "/usr/local/etc/unbound.opnsense.d"
UNBOUND_DROPIN_FILE = os.path.join(UNBOUND_DROPIN_DIR, "mihomo_forward.conf")

LOG_FILES = {
    "mihomo": "/var/log/mihomo.log",
    "tun": "/var/log/mihomo_tun.log",
}


def run_cmd(cmd, timeout=30):
    try:
        res = subprocess.run(
            cmd,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            timeout=timeout,
            check=False,
        )
        return res.returncode, res.stdout.strip()
    except Exception as exc:
        return 1, str(exc)


def load_settings():
    defaults = {
        "enabled": False,
        "tun_mode": "tun2socks",
        "tun_device": "tun_3000",
        "tun_address": "10.198.0.1",
        "tun_netmask": 30,
        "tun_mtu": 1500,
        "mixed_port": 7890,
        "dns_enable": True,
        "dns_port": 5353,
        "unbound_forward": True,
        "controller_listen": "0.0.0.0:9090",
        "secret": "",
        "external_ui_url": "https://github.com/Zephyruso/zashboard/releases/latest/download/dist-no-fonts.zip",
        "log_level": "warning",
    }
    if os.path.isfile(SETTINGS_FILE):
        try:
            with open(SETTINGS_FILE, "r", encoding="utf-8") as fh:
                data = json.load(fh)
            if isinstance(data, dict):
                defaults.update(data)
        except (OSError, json.JSONDecodeError) as exc:
            sys.stderr.write(f"[mihomo_ctl] Failed to load {SETTINGS_FILE}: {exc}\n")
    return defaults


def is_process_running(name):
    rc, _ = run_cmd(["pgrep", "-x", name], timeout=5)
    return rc == 0


def detect_unbound_conflict():
    """
    Check if Unbound already has a root `forward-zone: name: "."` configured
    outside our own drop-in file (e.g. via OPNsense GUI Query Forwarding / DoT).
    """
    candidates = [
        "/var/unbound/etc/dot.conf",
        "/var/unbound/unbound.conf",
    ]
    for path in glob.glob(os.path.join(UNBOUND_DROPIN_DIR, "*.conf")):
        if os.path.abspath(path) != os.path.abspath(UNBOUND_DROPIN_FILE):
            candidates.append(path)

    root_fwd_re = re.compile(r'name\s*:\s*"\."', re.IGNORECASE)
    for path in candidates:
        if not os.path.isfile(path):
            continue
        try:
            with open(path, "r", encoding="utf-8", errors="ignore") as fh:
                in_fwd = False
                for line in fh:
                    stripped = line.strip()
                    if stripped.startswith("#"):
                        continue
                    if stripped.startswith("forward-zone:"):
                        in_fwd = True
                        continue
                    if stripped.endswith(":") and not stripped.startswith(("name:", "forward-")):
                        in_fwd = False
                    if in_fwd and root_fwd_re.search(stripped):
                        return f"Conflicting root forward-zone found in {path}. Disable global Query Forwarding / DoT in Unbound GUI."
        except OSError as exc:
            sys.stderr.write(f"[mihomo_ctl] Could not read {path}: {exc}\n")
            continue
    return ""


def reload_unbound():
    rc, out = run_cmd(["configctl", "unbound", "reload"], timeout=20)
    if rc != 0:
        rc, out = run_cmd(["configctl", "unbound", "restart"], timeout=30)
    return rc, out


def check_unbound_config():
    rc, out = run_cmd(["configctl", "unbound", "check"], timeout=15)
    if rc == 0 and "error" not in out.lower():
        return True, out
    if shutil.which("unbound-checkconf"):
        rc2, out2 = run_cmd(["unbound-checkconf"], timeout=15)
        return rc2 == 0, out2
    return rc == 0, out


def enable_unbound_forward(settings):
    if not settings.get("unbound_forward") or not settings.get("dns_enable"):
        return disable_unbound_forward()

    conflict = detect_unbound_conflict()
    if conflict:
        return {"status": "warning", "active": False, "message": conflict}

    os.makedirs(UNBOUND_DROPIN_DIR, exist_ok=True)
    dns_port = int(settings.get("dns_port", 5353))
    dropin_content = (
        "# Managed by OPNsense os-mihomo plugin. Do not edit manually.\n"
        "server:\n"
        "    do-not-query-localhost: no\n\n"
        "forward-zone:\n"
        '    name: "."\n'
        f"    forward-addr: 127.0.0.1@{dns_port}\n"
    )

    prev_content = None
    if os.path.isfile(UNBOUND_DROPIN_FILE):
        with open(UNBOUND_DROPIN_FILE, "r", encoding="utf-8") as fh:
            prev_content = fh.read()
        if prev_content == dropin_content:
            return {"status": "ok", "active": True, "message": "Unbound forwarding already up to date"}

    with open(UNBOUND_DROPIN_FILE, "w", encoding="utf-8") as fh:
        fh.write(dropin_content)

    # Trigger OPNsense unbound template/check
    ok, out = check_unbound_config()
    if not ok:
        # Roll back immediately so Unbound is never left broken
        if prev_content is not None:
            with open(UNBOUND_DROPIN_FILE, "w", encoding="utf-8") as fh:
                fh.write(prev_content)
        else:
            try:
                os.remove(UNBOUND_DROPIN_FILE)
            except OSError:
                pass
        return {"status": "error", "active": False, "message": f"unbound check failed (rolled back): {out}"}

    reload_unbound()
    return {"status": "ok", "active": True, "message": f"Unbound forwarding enabled -> 127.0.0.1@{dns_port}"}


def disable_unbound_forward():
    if os.path.isfile(UNBOUND_DROPIN_FILE):
        try:
            os.remove(UNBOUND_DROPIN_FILE)
        except OSError as exc:
            return {"status": "error", "active": True, "message": str(exc)}
        reload_unbound()
        return {"status": "ok", "active": False, "message": "Unbound forwarding disabled"}
    return {"status": "ok", "active": False, "message": "Unbound forwarding already inactive"}


def sync_config_yaml(settings):
    """
    Synchronize only system-managed keys from MVC settings.json into config.yaml
    without disturbing proxies, proxy-providers, proxy-groups, or rules.
    """
    os.makedirs(CONF_DIR, exist_ok=True)
    if not os.path.isfile(CONFIG_FILE) and os.path.isfile(SAMPLE_FILE):
        shutil.copy2(SAMPLE_FILE, CONFIG_FILE)

    if not os.path.isfile(CONFIG_FILE):
        return {"status": "skipped", "message": "config.yaml does not exist yet"}

    with open(CONFIG_FILE, "r", encoding="utf-8") as fh:
        raw_text = fh.read()

    if HAS_YAML:
        data = yaml.safe_load(raw_text)
        if not isinstance(data, dict):
            data = {}

        data["mixed-port"] = int(settings.get("mixed_port", 7890))
        data["external-controller"] = str(settings.get("controller_listen", "0.0.0.0:9090"))
        data["external-ui"] = os.path.join(CONF_DIR, "ui")
        if settings.get("external_ui_url"):
            data["external-ui-url"] = str(settings["external_ui_url"])
        if settings.get("secret"):
            data["secret"] = str(settings["secret"])
        data["log-level"] = str(settings.get("log_level", "warning"))

        dns = data.get("dns")
        if not isinstance(dns, dict):
            dns = {}
        dns["enable"] = bool(settings.get("dns_enable", True))
        dns["listen"] = f"127.0.0.1:{int(settings.get('dns_port', 5353))}"
        data["dns"] = dns

        tun = data.get("tun")
        if not isinstance(tun, dict):
            tun = {}
        tun_mode = settings.get("tun_mode", "tun2socks")
        tun["enable"] = (tun_mode == "native")
        tun["device"] = str(settings.get("tun_device", "tun_3000"))
        tun["mtu"] = int(settings.get("tun_mtu", 1500))
        data["tun"] = tun

        new_text = yaml.safe_dump(data, sort_keys=False, allow_unicode=True)
    else:
        # Minimal regex fallback if PyYAML is not installed
        new_text = raw_text
        replacements = [
            (r"(?m)^mixed-port:.*$", f"mixed-port: {int(settings.get('mixed_port', 7890))}"),
            (r"(?m)^external-controller:.*$", f"external-controller: '{settings.get('controller_listen', '0.0.0.0:9090')}'"),
            (r"(?m)^log-level:.*$", f"log-level: {settings.get('log_level', 'warning')}"),
        ]
        if settings.get("secret"):
            replacements.append((r"(?m)^secret:.*$", f"secret: '{settings['secret']}'"))
        for pattern, repl in replacements:
            if re.search(pattern, new_text):
                new_text = re.sub(pattern, repl, new_text, count=1)

    tmp_path = CONFIG_FILE + ".sync.tmp"
    with open(tmp_path, "w", encoding="utf-8") as fh:
        fh.write(new_text)
    os.replace(tmp_path, CONFIG_FILE)
    return {"status": "ok", "message": "config.yaml synchronized"}


def cmd_sync():
    settings = load_settings()
    cfg_res = sync_config_yaml(settings)
    if settings.get("enabled") and settings.get("unbound_forward") and settings.get("dns_enable"):
        if is_process_running("mihomo"):
            ub_res = enable_unbound_forward(settings)
        else:
            # Will be enabled in rc.d start_postcmd once mihomo is listening
            ub_res = {"status": "pending", "active": os.path.isfile(UNBOUND_DROPIN_FILE)}
    else:
        ub_res = disable_unbound_forward()
    print(json.dumps({"config": cfg_res, "unbound": ub_res}))


def cmd_saveconfig():
    if not os.path.isfile(CANDIDATE_FILE):
        print(json.dumps({"status": "error", "message": "No candidate configuration found"}))
        return

    if os.path.isfile(MIHOMO_BIN) and os.access(MIHOMO_BIN, os.X_OK):
        rc, out = run_cmd([MIHOMO_BIN, "-t", "-d", CONF_DIR, "-f", CANDIDATE_FILE], timeout=20)
        if rc != 0:
            try:
                os.remove(CANDIDATE_FILE)
            except OSError:
                pass
            print(json.dumps({"status": "error", "message": f"mihomo -t validation failed:\n{out}"}))
            return

    os.makedirs(CONF_DIR, exist_ok=True)
    if os.path.isfile(CONFIG_FILE):
        shutil.copy2(CONFIG_FILE, CONFIG_FILE + ".bak")

    shutil.move(CANDIDATE_FILE, CONFIG_FILE)
    os.chmod(CONFIG_FILE, 0o600)
    print(json.dumps({"status": "ok", "message": "Configuration validated and saved"}))


def cmd_statusjson():
    settings = load_settings()
    mihomo_up = is_process_running("mihomo")
    tun_up = is_process_running("hev-socks5-tunnel") or is_process_running("tun2socks")
    ub_active = os.path.isfile(UNBOUND_DROPIN_FILE)
    ub_warn = detect_unbound_conflict() if settings.get("unbound_forward") else ""

    print(json.dumps({
        "status": "running" if mihomo_up else "stopped",
        "mihomo": "running" if mihomo_up else "stopped",
        "tun": "running" if tun_up else "stopped",
        "tun_mode": settings.get("tun_mode", "tun2socks"),
        "tun_device": settings.get("tun_device", "tun_3000"),
        "unbound_forward": "active" if ub_active else "inactive",
        "unbound_warning": ub_warn,
    }))


def cmd_logs(target):
    path = LOG_FILES.get(target, LOG_FILES["mihomo"])
    if not os.path.isfile(path):
        print(f"[info] Log file not created yet: {path}")
        return
    try:
        with open(path, "r", encoding="utf-8", errors="replace") as fh:
            lines = fh.readlines()
        if len(lines) > 5000:
            lines = lines[-5000:]
            with open(path, "w", encoding="utf-8") as fh:
                fh.writelines(lines)
        sys.stdout.write("".join(lines[-200:]))
    except Exception as exc:
        print(f"[error] Failed to read log: {exc}")


def cmd_clearlogs(target):
    path = LOG_FILES.get(target, LOG_FILES["mihomo"])
    try:
        with open(path, "w", encoding="utf-8") as fh:
            fh.write("")
    except OSError:
        pass
    print("ok")


def cmd_coreinfo():
    arch = platform.machine()
    mihomo_ver = "not installed"
    if os.path.isfile(MIHOMO_BIN) and os.access(MIHOMO_BIN, os.X_OK):
        rc, out = run_cmd([MIHOMO_BIN, "-v"], timeout=5)
        if rc == 0 and out:
            mihomo_ver = out.splitlines()[0].strip()

    tun_bin = "not installed"
    if os.path.isfile(HEV_BIN):
        tun_bin = "hev-socks5-tunnel"
    elif os.path.isfile(TUN2SOCKS_BIN):
        tun_bin = "tun2socks"

    print(json.dumps({
        "status": "ok",
        "arch": arch,
        "mihomo_version": mihomo_ver,
        "tun_binary": tun_bin,
    }))


def cmd_updatecore():
    arch = platform.machine().lower()
    if arch in ("amd64", "x86_64"):
        asset_prefix = "mihomo-freebsd-amd64-compatible-"
    elif arch in ("arm64", "aarch64"):
        asset_prefix = "mihomo-freebsd-arm64-"
    else:
        print(json.dumps({"status": "error", "message": f"Unsupported architecture: {arch}"}))
        return

    api_url = "https://api.github.com/repos/MetaCubeX/mihomo/releases/latest"
    try:
        req = urllib.request.Request(api_url, headers={"User-Agent": "os-mihomo-opnsense/1.0"})
        with urllib.request.urlopen(req, timeout=20) as resp:
            release = json.loads(resp.read().decode("utf-8"))
        tag = release["tag_name"]
        dl_url = None
        expected_sha256 = None
        for asset in release.get("assets", []):
            name = asset.get("name", "")
            if name.startswith(asset_prefix) and name.endswith(".gz"):
                dl_url = asset["browser_download_url"]
                digest = asset.get("digest") or ""
                if digest.startswith("sha256:"):
                    expected_sha256 = digest.split(":", 1)[1].strip().lower()
                break
        if not dl_url:
            print(json.dumps({"status": "error", "message": f"No FreeBSD asset matching {asset_prefix}*.gz in {tag}"}))
            return

        with tempfile.TemporaryDirectory() as tmpdir:
            gz_path = os.path.join(tmpdir, "mihomo.gz")
            bin_path = os.path.join(tmpdir, "mihomo")
            req_dl = urllib.request.Request(dl_url, headers={"User-Agent": "os-mihomo-opnsense/1.0"})
            hasher = hashlib.sha256()
            with urllib.request.urlopen(req_dl, timeout=120) as r_in, open(gz_path, "wb") as f_out:
                while True:
                    chunk = r_in.read(65536)
                    if not chunk:
                        break
                    hasher.update(chunk)
                    f_out.write(chunk)

            actual_sha256 = hasher.hexdigest().lower()
            if expected_sha256 and actual_sha256 != expected_sha256:
                print(json.dumps({
                    "status": "error",
                    "message": f"SHA256 mismatch for {tag}: expected {expected_sha256}, got {actual_sha256}",
                }))
                return

            with gzip.open(gz_path, "rb") as g_in, open(bin_path, "wb") as f_out:
                shutil.copyfileobj(g_in, f_out)
            os.chmod(bin_path, 0o755)

            rc, ver_out = run_cmd([bin_path, "-v"], timeout=10)
            if rc != 0:
                print(json.dumps({"status": "error", "message": f"Downloaded binary failed verification: {ver_out}"}))
                return

            was_running = is_process_running("mihomo")
            if was_running:
                run_cmd(["/usr/local/etc/rc.d/mihomo", "onestop"], timeout=20)

            shutil.copy2(bin_path, MIHOMO_BIN)
            os.chmod(MIHOMO_BIN, 0o755)

            if was_running:
                run_cmd(["/usr/local/etc/rc.d/mihomo", "onestart"], timeout=20)

        print(json.dumps({"status": "ok", "version": tag, "message": f"Updated Mihomo to {tag}"}))
    except Exception as exc:
        print(json.dumps({"status": "error", "message": f"Update failed: {exc}"}))


def main():
    if len(sys.argv) < 2:
        sys.exit(1)
    action = sys.argv[1]
    if action == "sync":
        cmd_sync()
    elif action == "unbound-enable":
        print(json.dumps(enable_unbound_forward(load_settings())))
    elif action == "unbound-disable":
        print(json.dumps(disable_unbound_forward()))
    elif action == "saveconfig":
        cmd_saveconfig()
    elif action == "statusjson":
        cmd_statusjson()
    elif action == "logs":
        cmd_logs(sys.argv[2] if len(sys.argv) > 2 else "mihomo")
    elif action == "clearlogs":
        cmd_clearlogs(sys.argv[2] if len(sys.argv) > 2 else "mihomo")
    elif action == "coreinfo":
        cmd_coreinfo()
    elif action == "updatecore":
        cmd_updatecore()
    else:
        print(json.dumps({"status": "error", "message": f"Unknown action: {action}"}))
        sys.exit(1)


if __name__ == "__main__":
    main()
