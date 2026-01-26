<?php
$log_file = "/var/log/clash.log";
$max_lines = 5000;
$display_lines = 200; // Интерфейс показывает только последние 200 строк

if (!file_exists($log_file)) {
    echo "[Ошибка] Файл журнала не найден!";
    exit;
}

$log = new SplFileObject($log_file, 'r');
$log->seek(PHP_INT_MAX);
$total_lines = $log->key();

$log_content = [];
$log->rewind();

// Оставь только последнее $max_lines ОК
$start_line = max(0, $total_lines - $max_lines);
$log->seek($start_line);

while (!$log->eof()) {
    $log_content[] = trim($log->fgets());
}

// Перезаписывать файл только в том случае, если журнал превышает $max_lines
if ($total_lines > $max_lines) {
    file_put_contents($log_file, implode("\n", $log_content) . "\n");
}

// Получить ближайшие строки $display_lines для отображения
$display_content = array_slice($log_content, -$display_lines);
echo implode("\n", $display_content);
?>
