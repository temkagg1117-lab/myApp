# Run after: flutter create --platforms=android,ios,web .
$ErrorActionPreference = 'Stop'
$manifest = 'android/app/src/main/AndroidManifest.xml'
if (!(Test-Path $manifest)) { throw "Run flutter create before this script: $manifest not found" }
$content = Get-Content -Raw -Encoding UTF8 $manifest
foreach ($permission in @('INTERNET', 'RECORD_AUDIO', 'CAMERA')) {
    if ($content -notmatch ('android.permission.' + $permission)) {
        $node = '<uses-permission android:name="android.permission.' + $permission + '" />'
        $content = $content -replace '(<manifest\b[^>]*>)', ('$1' + "`n    " + $node)
    }
}
Set-Content -Encoding UTF8 -Path $manifest -Value $content
Write-Host 'Android INTERNET, RECORD_AUDIO, CAMERA permissions applied.'
Write-Host 'Check android/app/build.gradle.kts minSdk >= 23 if OCR build complains.'

# Local development only: adb reverse + http://127.0.0.1:8081 for meeting STT.
# Allow cleartext ONLY in the Android debug manifest; release still requires HTTPS.
$debugManifest = 'android/app/src/debug/AndroidManifest.xml'
if (!(Test-Path (Split-Path $debugManifest))) {
    New-Item -ItemType Directory -Force -Path (Split-Path $debugManifest) | Out-Null
}
if (!(Test-Path $debugManifest)) {
    $debugContent = '<manifest xmlns:android="http://schemas.android.com/apk/res/android">' + "`n" +
        '    <application android:usesCleartextTraffic="true" />' + "`n" + '</manifest>'
} else {
    $debugContent = Get-Content -Raw -Encoding UTF8 $debugManifest
    if ($debugContent -notmatch 'usesCleartextTraffic') {
        if ($debugContent -match '<application\b') {
            $debugContent = $debugContent -replace '<application\b', '<application android:usesCleartextTraffic="true"'
        } else {
            $debugContent = $debugContent -replace '</manifest>',
                ('    <application android:usesCleartextTraffic="true" />' + "`n" + '</manifest>')
        }
    }
}
Set-Content -Encoding UTF8 -Path $debugManifest -Value $debugContent
Write-Host 'Debug-only HTTP access enabled for local meeting STT (adb reverse tcp:8081).'
