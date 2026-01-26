<?php
require_once("guiconfig.inc");
include("head.inc");
include("fbegin.inc");

define('ENV_FILE', '/usr/local/etc/clash/sub/env');
define('LOG_FILE', '/var/log/sub.log');

function log_message($message, $log_file = LOG_FILE) {
    $time = date("Y-m-d H:i:s");
    $log_entry = "[{$time}] {$message}\n";
    try {
        file_put_contents($log_file, $log_entry, FILE_APPEND | LOCK_EX);
    } catch (Exception $e) {
        error_log("Запись журнала не удалась: " . $e->getMessage());
    }
}

function clear_log($log_file = LOG_FILE) {
    try {
        file_put_contents($log_file, '', LOCK_EX);
    } catch (Exception $e) {
        error_log("Очистка журнала не удалась: " . $e->getMessage());
    }
}

function save_env_variable($key, $value, $env_file = ENV_FILE) {
    if (empty($key) || empty($value)) return false;

    $lines = file_exists($env_file) ? file($env_file, FILE_IGNORE_NEW_LINES | FILE_SKIP_EMPTY_LINES) : [];
    $new_lines = [];

    foreach ($lines as $line) {
        if (!preg_match("/^export {$key}=.*$/", $line)) {
            $new_lines[] = $line;
        }
    }

    $new_lines[] = "export {$key}='{$value}'";
    try {
        file_put_contents($env_file, implode("\n", $new_lines) . "\n", LOCK_EX);
        return true;
    } catch (Exception $e) {
        error_log("Не удалось сохранить переменные среды: " . $e->getMessage());
        return false;
    }
}

function load_env_variables($env_file = ENV_FILE) {
    $env_vars = [];
    if (file_exists($env_file)) {
        $env_lines = file($env_file, FILE_IGNORE_NEW_LINES | FILE_SKIP_EMPTY_LINES);
        foreach ($env_lines as $line) {
            if (preg_match('/^export (\w+)=\'?(.*?)\'?$/', $line, $matches)) {
                $env_vars[$matches[1]] = $matches[2];
            }
        }
    }
    return $env_vars;
}

$message = '';

function handle_form_submission() {
    global $message;

    if ($_SERVER['REQUEST_METHOD'] === 'POST') {
        if (isset($_POST['save'])) {
            $url = filter_input(INPUT_POST, 'subscribe_url', FILTER_SANITIZE_URL);
            $secret = filter_input(INPUT_POST, 'clash_secret', FILTER_SANITIZE_STRING);

            clear_log();

            $url_saved = save_env_variable('CLASH_URL', $url);
            $secret_saved = save_env_variable('CLASH_SECRET', $secret);

            if ($url_saved) {
                log_message("Адрес подписки сохранен：{$url}");
            } else {
                $message .= "<div class='alert alert-danger'>Не удалось сохранить адрес подписки！</div>";
            }

            if ($secret_saved) {
                log_message("Электронный ключ сохранен.");
            } else {
                $message .= "<div class='alert alert-danger'>Не удалось сохранить ключ безопасности！</div>";
            }

            if (!$message) {
                $message = "<div class='alert alert-success'>Настройки успешно сохранены. </div>";
            }
        }

        if (isset($_POST['action']) && $_POST['action'] === 'Подпишитесь сейчас') {
            clear_log();

            // Очистить временные файлы
            @unlink("/usr/local/etc/clash/sub/temp/clash_config.yaml");
            @unlink("/usr/local/etc/clash/sub/temp/proxies.txt");
            @unlink("/usr/local/etc/clash/sub/temp/config.yaml");

            $cmd = escapeshellcmd("bash /usr/local/etc/clash/sub/sub.sh");
            exec($cmd . " >> " . LOG_FILE . " 2>&1", $output_lines, $return_var);
            log_message("Операция подписки завершена.");
            $message = "<div class='alert alert-info'>Операция подписки выполнена.</div>";
        }
    }
}

$env_vars = load_env_variables();
$current_url = $env_vars['CLASH_URL'] ?? '';
$current_secret = $env_vars['CLASH_SECRET'] ?? '';

handle_form_submission();
$env_vars = load_env_variables();
$current_url = $env_vars['CLASH_URL'] ?? '';
$current_secret = $env_vars['CLASH_SECRET'] ?? '';

$log_lines = file_exists(LOG_FILE) ? file(LOG_FILE) : [];
$log_tail = array_slice($log_lines, -100);
$log_content = htmlspecialchars(implode("", $log_tail));
?>

<!-- форма страницы -->
<section class="page-content-main">
    <div class="container-fluid">
        <div class="row">
            <!-- Подсказка -->
            <?php if (!empty($message)): ?>
                <div class="col-xs-12">
                    <?= $message ?>
                </div>
            <?php endif; ?>

            <!-- Управление подпиской -->
            <section class="col-xs-12">
                <div class="content-box tab-content table-responsive __mb">
                    <table class="table table-striped">
                        <tbody>
                            <tr><td><strong>Clash Управление подпиской</strong></td></tr>
                            <tr>
                                <td>
                                    <form method="post" class="form-group">
                                        <label for="subscribe_url">Адрес подписки：</label>
                                        <input type="text" id="subscribe_url" name="subscribe_url" value="<?= htmlspecialchars($current_url); ?>" class="form-control" placeholder="Введите адрес подписки" autocomplete="off" />
                                        <label for="clash_secret">ключ доступа：</label>
                                        <input type="text" id="clash_secret" name="clash_secret" value="<?= htmlspecialchars($current_secret); ?>" class="form-control" placeholder="Введите ключ безопасности" autocomplete="off" />
                                        <br>
                                        <button type="submit" name="save" class="btn btn-danger"><i class="fa fa-save"></i> Сохранить настройки</button>
                                        <button type="submit" name="action" value="立即订阅" class="btn btn-success"><i class="fa fa-sync"></i> Начать подписку</button>
                                    </form>
                                </td>
                            </tr>
                        </tbody>
                    </table>
                </div>
            </section>

            <!-- Отображение журнала в реальном времени -->
            <section class="col-xs-12">
                <div class="content-box tab-content table-responsive __mb">
                    <table class="table table-striped">
                        <tbody>
                            <tr><td><strong>Просмотр журнала</strong></td></tr>
                            <tr>
                                <td>
                                    <form class="form-group">
                                        <textarea readonly style="max-width:none" name="log_content" rows="20" class="form-control"><?= $log_content; ?></textarea>
                                    </form>
                                </td>
                            </tr>
                        </tbody>
                    </table>
                </div>
            </section>
        </div>
    </div>
</section>

<?php include("foot.inc"); ?>