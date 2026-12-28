param([switch]$SkipBuild)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) { throw 'Flutter ontbreekt in PATH.' }
function Run-Flutter {
  & flutter @args
  if ($LASTEXITCODE -ne 0) { throw "Flutter mislukt: $args" }
}
Write-Host '1/4 Android-project voorbereiden' -ForegroundColor Cyan
if (-not (Test-Path 'android/app')) {
  Run-Flutter create --platforms=android --project-name bezorgroute --org nl.routehelper .
}
if (Test-Path 'test/widget_test.dart') { Remove-Item 'test/widget_test.dart' -Force }
$kotlin = 'android/app/src/main/kotlin/nl/routehelper/bezorgroute'
New-Item -ItemType Directory -Force -Path $kotlin | Out-Null
Copy-Item 'platform_overrides/MainActivity.kt' "$kotlin/MainActivity.kt" -Force
Copy-Item 'platform_overrides/AndroidManifest.xml' 'android/app/src/main/AndroidManifest.xml' -Force
$gradle = 'android/app/build.gradle.kts'
if (-not (Test-Path $gradle)) { $gradle = 'android/app/build.gradle' }
$content = Get-Content $gradle -Raw
$content = $content -replace 'minSdk\s*=\s*flutter\.minSdkVersion', 'minSdk = 24'
$content = $content -replace 'minSdkVersion\s+flutter\.minSdkVersion', 'minSdkVersion 24'
[System.IO.File]::WriteAllText((Join-Path $PSScriptRoot $gradle), $content, (New-Object System.Text.UTF8Encoding($false)))
Write-Host '2/4 Dependencies' -ForegroundColor Cyan
Run-Flutter pub get
Write-Host '3/4 Tests en analyse' -ForegroundColor Cyan
Run-Flutter analyze --no-fatal-infos --no-fatal-warnings
Run-Flutter test
if (-not $SkipBuild) {
  Write-Host '4/4 Debug APK bouwen' -ForegroundColor Cyan
  Run-Flutter build apk --debug
  Write-Host "APK: $PSScriptRoot\build\app\outputs\flutter-apk\app-debug.apk" -ForegroundColor Green
}
