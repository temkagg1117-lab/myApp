$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..')
Set-Location $root
$adb = Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe'
if (!(Test-Path $adb)) { throw 'adb.exe not found. Install Android SDK Platform Tools.' }
if (!(Test-Path 'android/app/src/main/AndroidManifest.xml')) {
    throw 'First run: flutter create --platforms=android . and .\tool\setup_android.ps1'
}
& $adb devices
& $adb reverse tcp:8081 tcp:8081
if ($LASTEXITCODE -ne 0) { throw 'adb reverse failed. Check USB debugging and device authorization.' }
Write-Host 'USB port forwarding enabled: device 127.0.0.1:8081 -> PC meeting_server'
flutter run --dart-define=VOICEFLOW_MEETING_API_BASE_URL=http://127.0.0.1:8081
