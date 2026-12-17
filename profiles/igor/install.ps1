$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$root = Join-Path $env:USERPROFILE 'Igor3D'
$kit = Join-Path $root 'agent-kit'
function Find-Pi {
    foreach ($name in @('pi.cmd','pi.exe')) {
        $command = Get-Command $name -ErrorAction SilentlyContinue
        if ($command) { return $command.Source }
    }
    $managed = Join-Path $env:USERPROFILE '.pi\agent\bin\pi.cmd'
    if (Test-Path $managed) { return $managed }
}
$pi = Find-Pi
if (-not $pi) {
    $installer = Join-Path $env:TEMP ("pi-install-" + [guid]::NewGuid() + ".ps1")
    Invoke-WebRequest -UseBasicParsing https://pi.dev/install.ps1 -OutFile $installer
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $installer
    $piExit = $LASTEXITCODE
    $env:Path += ';' + [Environment]::GetEnvironmentVariable('Path','User') + ';' + [Environment]::GetEnvironmentVariable('Path','Machine')
    $pi = Find-Pi
    # The Pi installer can fail on its last cosmetic step (parent shell lookup via WMI) after Pi is installed.
    if ($piExit -ne 0 -and $pi) { Write-Host "Pi installer reported code $piExit, but Pi is installed: $pi. Continuing." }
    if ($piExit -ne 0 -and -not $pi) { throw 'Pi installation failed' }
}
if (-not $pi) { throw 'Pi launcher was not found' }
foreach ($dir in @('extensions','tools3d')) {
    New-Item -ItemType Directory -Force -Path (Join-Path $kit $dir) | Out-Null
}
# Раскладка pi_home (T2008): web.ts лежит в core/extensions репозитория, а в zip (scripts/build_igor_zip.sh) — рядом, в extensions/.
$core = Join-Path $PSScriptRoot '..\..\core\extensions\web.ts'
$web = if (Test-Path -LiteralPath $core) { $core } else { Join-Path $PSScriptRoot 'extensions/web.ts' }
Copy-Item $web (Join-Path $kit 'extensions/web.ts') -Force
foreach ($file in @('extensions/model.ts','tools3d/inspect.mjs','package.json')) {
    Copy-Item (Join-Path $PSScriptRoot $file) (Join-Path $kit $file) -Force
}
$work = Join-Path $root 'work'
New-Item -ItemType Directory -Force -Path $work | Out-Null
if (-not (Test-Path (Join-Path $work 'AGENTS.md'))) {
    $agents = Join-Path $PSScriptRoot 'tools3d/AGENTS.md'
    if (-not (Test-Path -LiteralPath $agents)) { $agents = Join-Path $PSScriptRoot 'template/AGENTS.md' }
    Copy-Item $agents (Join-Path $work 'AGENTS.md')
}
$launch = Join-Path $root 'Igor3D.cmd'
# Путь к pi не зашиваем как есть: .cmd пишется в ANSI (cp1251), а cmd читает его в OEM (cp866),
# и кириллица в имени профиля (C:\Users\Игорь) ломает путь. Префикс профиля — через %USERPROFILE%.
$piRef = $pi
if ($piRef.StartsWith($env:USERPROFILE, [StringComparison]::OrdinalIgnoreCase)) {
    $piRef = '%USERPROFILE%' + $piRef.Substring($env:USERPROFILE.Length)
}
@'
@echo off
cd /d "%~dp0work"
set "PI_CODING_AGENT_DIR=%~dp0profile"
call "__PI__" --provider deepseek --model deepseek-flash -e "%~dp0agent-kit\extensions\web.ts" -e "%~dp0agent-kit\extensions\model.ts"
if errorlevel 1 pause
'@.Replace('__PI__',$piRef) | Set-Content -Encoding Default $launch
Write-Host "Start: $launch"
Write-Host 'On first start use /login and select DeepSeek, or set DEEPSEEK_API_KEY.'
