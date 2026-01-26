<?php
require_once("guiconfig.inc");
include("head.inc");
include("fbegin.inc");

// Путь к файлу конфигурации
$config_file = "/usr/local/etc/clash/config.yaml";
$log_file = "/var/log/clash.log";

// Инициализировать переменные сообщения
$message = "";

// Общие функции для выполнения команд
function execCommand($command) {
    exec($command, $output, $return_var);
    return [$output, $return_var];
}

// Получить статус загрузки
function getAutostartStatus() {
    return trim(shell_exec("sysrc -n clash_enable")) === "YES" ? "YES" : "NO";
}

// Выполнение сервисных операций
function handleServiceAction($action) {
    $allowedActions = ['start', 'stop', 'restart'];
    if (!in_array($action, $allowedActions)) {
        return "Неверная операция!";
    }
    
    // Очистить журналы при перезагрузке
    if (in_array($action, ['restart'])) {
        file_put_contents("/var/log/clash.log", "");
    }

    list($output, $return_var) = execCommand("service clash " . escapeshellarg($action));

    $messages = [
        'start' => ["Clash Запущен", "Clash Не запущен"],
        'stop' => ["clash Остановлен！", "clash Остановка службы не удалась！"],
        'restart' => ["clash Служба успешно перезапущена！", "clash Перезапуск службы не удался！"]
    ];
    return $return_var === 0 ? $messages[$action][0] : $messages[$action][1];
}

// Сохранить файл конфигурации
function saveConfig($file, $content) {
    if (!is_writable($file)) {
        return "Не удалось сохранить конфигурацию. Убедитесь, что файл доступен для записи.";
    }

    if (empty(trim($content))) {
        return "Содержимое конфигурации не может быть пустым.！";
    }

    return file_put_contents($file, $content) !== false ? "Конфигурация успешно сохранена！" : "Не удалось сохранить конфигурацию！";
}

// Обработка отправки формы
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $action = filter_input(INPUT_POST, 'action', FILTER_SANITIZE_STRING);

    switch ($action) {
        case 'save_config':
            $config_content = filter_input(INPUT_POST, 'config_content', FILTER_UNSAFE_RAW);
            $message = saveConfig($config_file, $config_content);
            break;
        case 'toggle_autostart':
            $newStatus = getAutostartStatus() === "YES" ? "NO" : "YES";
            $message = setAutostartStatus($newStatus);
            break;
        default:
            $message = handleServiceAction($action);
    }
}

// Чтение содержимого файла конфигурации
$config_content = file_exists($config_file) ? htmlspecialchars(file_get_contents($config_file)) : "Файл конфигурации не найден！";
?>

<!--Отображение формы страницы -->
<div>
    <?php if (!empty($message)): ?>
    <div class="alert alert-info">
        <?= htmlspecialchars($message); ?>
    </div>
    <?php endif; ?>
</div>
<section class="page-content-main">
    <div class="container-fluid">
        <div class="row">
            <!-- отображение статуса -->
            <section class="col-xs-12">
                <div class="content-box tab-content table-responsive __mb">
                    <table class="table table-striped">
                        <tbody>
                            <tr>
                                <td>
                                    <strong>Статус услуги</strong>
                                </td>
                            </tr>
                            <tr>
                                <td>
                                    <form id="clash-status" class="alert alert-secondary">
                                        <i class="fa fa-circle-notch fa-spin"></i> Проверяется...
                                    </form>
                                </td>
                            </tr>
                        </tbody>
                    </table>
                </div>
            </section>
            <!-- Сервисный контроль -->
            <section class="col-xs-12">
                <div class="content-box tab-content table-responsive __mb">
                    <table class="table table-striped">
                        <tbody>
                            <tr>
                                <td>
                                    <strong>Сервисный контроль</strong>
                                </td>
                            </tr>
                            <tr>
                                <td>
                                    <form method="post" class="form-inline">
                                        <button type="submit" name="action" value="start" class="btn btn-success">
                                            <i class="fa fa-play"></i> Запустить
                                        </button>
                                        <button type="submit" name="action" value="stop" class="btn btn-danger">
                                            <i class="fa fa-stop"></i> Остановить
                                        </button>
                                        <button type="submit" name="action" value="restart" class="btn btn-warning">
                                            <i class="fa fa-refresh"></i> Перезапустить
                                        </button>
                                    </form>
                                </td>
                            </tr>
                        </tbody>
                    </table>
                </div>
            </section>
            <!--Управление конфигурацией -->
            <section class="col-xs-12">
                <div class="content-box tab-content table-responsive __mb">
                    <table class="table table-striped">
                        <tbody>
                            <tr>
                                <td>
                                    <strong>Управление конфигурацией</strong>
                                </td>
                            </tr>
                            <tr>
                                <td>
                                    <form method="post">
                                        <textarea style="max-width:none" name="config_content" rows="10"
                                            class="form-control"><?= $config_content; ?></textarea>
                                        <br>
                                        <button type="submit" name="action" value="save_config" class="btn btn-danger">
                                            <i class="fa fa-save"></i> Сохранить конфигурацию
                                        </button>
                                    </form>
                                </td>
                            </tr>
                        </tbody>
                    </table>
                </div>
            </section>
            <!-- Журнал LOG -->
            <section class="col-xs-12">
                <div class="content-box tab-content table-responsive __mb">
                    <table class="table table-striped">
                        <tbody>
                            <tr>
                                <td>
                                    <strong>Просмотр журнала</strong>
                                </td>
                            </tr>
                            <tr>
                                <td>
                                    <form method="post">
                                        <textarea style="max-width:none" id="log-viewer" rows="10" class="form-control" readonly></textarea>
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

<script>
// Проверить статус услуги
function checkclashStatus() {
    fetch('/status_clash.php', { cache: 'no-store' })
        .then(response => response.json())
        .then(data => {
            const statusElement = document.getElementById('clash-status');
            if (data.status === "running") {
                statusElement.innerHTML = '<i class="fa fa-check-circle text-success"></i> clash Run';
                statusElement.className = "alert alert-success";
            } else {
                statusElement.innerHTML = '<i class="fa fa-times-circle text-danger"></i> clash Stop';
                statusElement.className = "alert alert-danger";
            }
        })
        .catch(error => {
            console.error("Проверка статуса не удалась:", error.message);
            const statusElement = document.getElementById('clash-status');
            statusElement.innerHTML = '<i class="fa fa-times-circle text-danger"></i> Проверка статуса не удалась';
            statusElement.className = "alert alert-danger";
        });
}

// Обновить журнал
function refreshLogs() {
    fetch('/status_clash_logs.php', { cache: 'no-store' })
        .then(response => response.text())
        .then(logContent => {
            const logViewer = document.getElementById('log-viewer');
            logViewer.value = logContent;
            logViewer.scrollTop = logViewer.scrollHeight;
        })
        .catch(error => {
            console.error("Обновление журнала не удалось:", error.message);
            const logViewer = document.getElementById('log-viewer');
            logViewer.value += "\n[ошибка] Невозможно загрузить журналы. Проверьте состояние сети или сервера.。\n";
            logViewer.scrollTop = logViewer.scrollHeight;
        });
}

// Инициализация
document.addEventListener('DOMContentLoaded', () => {
    checkclashStatus();
    refreshLogs();
    setInterval(checkclashStatus, 5000);
    setInterval(refreshLogs, 5000);
});
</script>

<?php include("foot.inc"); ?>
