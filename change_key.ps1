# Прокладка (T2008): см. update.ps1 в корне. Настоящий change_key.ps1 лежит в profiles\roman.
& (Join-Path (Join-Path (Join-Path $PSScriptRoot "profiles") "roman") "change_key.ps1") @args
