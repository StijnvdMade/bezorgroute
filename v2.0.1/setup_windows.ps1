param([switch]$SkipBuild)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) { throw 'Flutter ontbreekt in PATH.' }

function Invoke-BezorgRouteFlutter {
    & flutter @args
    if ($LASTEXITCODE -ne 0) { throw "Flutter mislukt: $args" }
}

Invoke-BezorgRouteFlutter pub get --enforce-lockfile
Invoke-BezorgRouteFlutter analyze --no-pub
Invoke-BezorgRouteFlutter test --no-pub
if (-not $SkipBuild) {
    Invoke-BezorgRouteFlutter build apk --debug --no-pub --target-platform android-arm64
    Write-Host "APK: $PSScriptRoot\build\app\outputs\flutter-apk\app-debug.apk"
}
