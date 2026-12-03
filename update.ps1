# Прокладка (T2008): ярлыки "Обновить агента" и "Сменить ключ", созданные до переезда music_mentor -> pi_home,
# указывают на app\update.ps1. Настоящий скрипт теперь в profiles\roman; обновление пересоздаёт ярлыки, а до этого работает эта прокладка.
param([switch]$NoPause)
$real = Join-Path (Join-Path (Join-Path $PSScriptRoot "profiles") "roman") "update.ps1"
if ($NoPause) { & $real -NoPause } else { & $real }
