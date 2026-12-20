param(
    [switch]$InstallApk,
    [string]$AvdName = ""
)

Set-Location "D:\apk_jajang"

# 1. Baca path Android SDK otomatis dari android\local.properties
$sdkDir = $env:ANDROID_HOME
if (-not $sdkDir -and (Test-Path "android\local.properties")) {
    $sdkLine = Get-Content "android\local.properties" | Where-Object { $_ -match "^sdk\.dir=" } | Select-Object -First 1
    if ($sdkLine) {
        $sdkDir = ($sdkLine -replace "^sdk\.dir=", "").Replace("\\", "\").Replace("\:", ":").Trim()
    }
}
if (-not $sdkDir) { $sdkDir = "$env:LOCALAPPDATA\Android\Sdk" }

$env:PATH = "$sdkDir\platform-tools;$sdkDir\emulator;$env:PATH"
Write-Host "[INFO] Android SDK: $sdkDir" -ForegroundColor DarkGray

# 2. Cek emulator/device aktif
$adbDevices = (adb devices) -match "device$" | Where-Object { $_ -notmatch "List of devices" }

if (-not $adbDevices) {
    if ([string]::IsNullOrWhiteSpace($AvdName)) {
        $avds = @(emulator -list-avds)
        if ($avds.Count -eq 0) {
            Write-Host "[ERROR] Tidak ada AVD ditemukan. Buat 1 emulator di Android Studio > Device Manager." -ForegroundColor Red
            exit 1
        }
        $AvdName = $avds[0]
    }
    Write-Host "[INFO] Menyalakan Android Emulator: $AvdName ..." -ForegroundColor Cyan
    Start-Process -FilePath "$sdkDir\emulator\emulator.exe" -ArgumentList "-avd `"$AvdName`" -no-snapshot-load"
    adb wait-for-device | Out-Null

    Write-Host "[INFO] Menunggu Android selesai boot..." -ForegroundColor Yellow
    while ((adb shell getprop sys.boot_completed).Trim() -ne "1") {
        Start-Sleep -Seconds 2
    }
    Start-Sleep -Seconds 3
}

$targetId = ((adb devices) -match "device$" | Where-Object { $_ -notmatch "List of devices" } | Select-Object -First 1).Split("`t")[0]
Write-Host "[OK] Target Android siap: $targetId" -ForegroundColor Green

# 3. Install APK release atau jalankan live debug
if ($InstallApk) {
    $apkPath = "D:\apk_jajang\build\app\outputs\flutter-apk\app-release.apk"
    if (-not (Test-Path $apkPath)) {
        flutter build apk --release
    }
    Write-Host "[INFO] Menginstal APK ke $targetId..." -ForegroundColor Cyan
    adb -s $targetId install -r -d $apkPath
    adb -s $targetId shell monkey -p com.jajang.app.apk_jajang -c android.intent.category.LAUNCHER 1 | Out-Null
    Write-Host "[DONE] APK Jajang sudah terbuka di emulator!" -ForegroundColor Green
} else {
    flutter run -d $targetId
}