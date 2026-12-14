param(
    [ValidateSet('tiny','base','small','medium','large-v3','turbo')]
    [string]$Model = 'small',
    [switch]$SkipModelDownload
)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$server = Join-Path $root 'meeting_server'
$venv = Join-Path $server '.venv'
$python = Join-Path $venv 'Scripts\python.exe'
Set-Location $server
$env:PYTHONIOENCODING = 'utf-8'

if (!(Test-Path $python)) {
    if (!(Get-Command py -ErrorAction SilentlyContinue)) {
        throw 'Python launcher py.exe not found. Install Python 3.11 (Windows) from python.org, then retry.'
    }
    $available = (& py -0p 2>&1 | Out-String)
    if ($available -match '3\.11') { $version = '-3.11' }
    elseif ($available -match '3\.12') { $version = '-3.12' }
    else { throw 'Python 3.11 or 3.12 required for this tested setup. Install Python 3.11 and retry. Check: py -0p' }
    Write-Host "Creating Windows Python virtual environment with $version ..."
    & py $version -m venv $venv
    if ($LASTEXITCODE -ne 0) { throw 'Python venv creation failed.' }
}

Write-Host 'Installing local faster-whisper packages (first time may take several minutes)...'
& $python -m pip install --upgrade pip
if ($LASTEXITCODE -ne 0) { throw 'pip upgrade failed.' }
& $python -m pip install -r (Join-Path $server 'requirements.txt')
if ($LASTEXITCODE -ne 0) { throw 'pip install failed.' }

$envPath = Join-Path $server '.env'
if (!(Test-Path $envPath)) { Copy-Item (Join-Path $server '.env.example') $envPath }
$content = Get-Content -Raw -Encoding UTF8 $envPath
if ($content -match '(?m)^WHISPER_MODEL=') {
    $content = [regex]::Replace($content, '(?m)^WHISPER_MODEL=.*$', "WHISPER_MODEL=$Model")
} else { $content = $content.TrimEnd() + "`r`nWHISPER_MODEL=$Model`r`n" }
if ($content -notmatch '(?m)^CLEANUP_MODE=') { $content += "`r`nCLEANUP_MODE=rules`r`n" }
if ($content -notmatch '(?m)^WHISPER_DEVICE=') { $content += "`r`nWHISPER_DEVICE=cpu`r`n" }
if ($content -notmatch '(?m)^WHISPER_COMPUTE_TYPE=') { $content += "`r`nWHISPER_COMPUTE_TYPE=int8`r`n" }
[System.IO.File]::WriteAllText($envPath, $content, ([System.Text.UTF8Encoding]::new($false)))
Write-Host 'Local .env configured. OPENAI_API_KEY is not used by this server.'

if (!$SkipModelDownload) {
    Write-Host "Downloading/caching Whisper model '$Model' (first run needs internet)..."
    & $python (Join-Path $server 'download_model.py') --model $Model
    if ($LASTEXITCODE -ne 0) { throw 'Whisper model download failed. Check internet and free disk space.' }
}
Write-Host 'Setup completed. Start server: powershell -ExecutionPolicy Bypass -File .\tool\start_meeting_server.ps1'
