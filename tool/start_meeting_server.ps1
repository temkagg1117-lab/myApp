$ErrorActionPreference = 'Stop'
$server = Join-Path (Resolve-Path (Join-Path $PSScriptRoot '..')) 'meeting_server'
$python = Join-Path $server '.venv\Scripts\python.exe'
if (!(Test-Path $python)) {
    throw 'Local Python server not installed. First run: powershell -ExecutionPolicy Bypass -File .\tool\setup_local_whisper.ps1'
}
Set-Location $server
$env:PYTHONIOENCODING = 'utf-8'
Write-Host 'Starting FREE LOCAL faster-whisper server on Windows (no OpenAI API)...'
Write-Host 'Health: http://127.0.0.1:8081/health'
& $python 'local_server.py'
if ($LASTEXITCODE -ne 0) { throw "Local Whisper server exited with code $LASTEXITCODE" }
