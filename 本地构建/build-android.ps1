$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
$NdkVersion = "28.2.13676358"

function Add-PathFront([string]$Dir) {
    if ($Dir -and (Test-Path $Dir)) {
        $env:PATH = $Dir + ";" + $env:PATH
    }
}

Add-PathFront "$env:USERPROFILE\.cargo\bin"

function Find-Jdk21 {
    if ($env:JAVA_HOME -and (Test-Path (Join-Path $env:JAVA_HOME "bin\java.exe"))) {
        return $env:JAVA_HOME
    }
    $roots = @(
        "C:\Program Files\Eclipse Adoptium",
        "C:\Program Files\Java",
        "C:\Program Files\Microsoft"
    )
    foreach ($root in $roots) {
        if (-not (Test-Path $root)) { continue }
        $hit = Get-ChildItem $root -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -match "jdk-?21" } |
            Select-Object -Last 1
        if ($hit) { return $hit.FullName }
    }
    return $null
}

function Find-AndroidSdk {
    foreach ($cand in @($env:ANDROID_HOME, $env:ANDROID_SDK_ROOT, "$env:LOCALAPPDATA\Android\Sdk")) {
        if ($cand -and (Test-Path $cand)) { return $cand }
    }
    return $null
}

$missing = @()
foreach ($name in @("cargo", "rustc", "rustup", "gradle")) {
    if (-not (Get-Command $name -ErrorAction SilentlyContinue)) { $missing += $name }
}
$jdk = Find-Jdk21
$sdk = Find-AndroidSdk
if (-not $jdk) { $missing += "JDK 21 (JAVA_HOME)" }
if (-not $sdk) { $missing += "Android SDK (ANDROID_HOME)" }
if ($missing.Count -gt 0) {
    throw "缺少: $($missing -join ', ')。先按 本地构建\NAS部署说明书.md 第 1 节安装，然后重新打开这个窗口。"
}

$env:JAVA_HOME = $jdk
$env:ANDROID_HOME = $sdk
$env:ANDROID_SDK_ROOT = $sdk
Add-PathFront (Join-Path $jdk "bin")

$ndkBin = Join-Path $sdk "ndk\$NdkVersion\toolchains\llvm\prebuilt\windows-x86_64\bin"
$need = @(
    $ndkBin,
    (Join-Path $sdk "platforms\android-35"),
    (Join-Path $sdk "cmake\3.22.1")
)
$absent = $need | Where-Object { -not (Test-Path $_) }
if ($absent) {
    throw "Android SDK 里还缺这些目录:`n$($absent -join "`n")"
}

$clang = Join-Path $ndkBin "aarch64-linux-android26-clang.cmd"
$ar = Join-Path $ndkBin "llvm-ar.exe"
if (-not (Test-Path $clang)) { throw "没有找到 $clang" }
if (-not (Test-Path $ar)) { throw "没有找到 $ar" }

Write-Host "==> 添加 Rust 安卓目标 aarch64-linux-android"
& rustup target add aarch64-linux-android
if ($LASTEXITCODE -ne 0) { throw "rustup target add 失败" }

$env:PATH = $ndkBin + ";" + $env:PATH
$env:CC_aarch64_linux_android = $clang
$env:CXX_aarch64_linux_android = (Join-Path $ndkBin "aarch64-linux-android26-clang++.cmd")
$env:AR_aarch64_linux_android = $ar
$env:RANLIB_aarch64_linux_android = (Join-Path $ndkBin "llvm-ranlib.exe")
$env:CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER = $clang
$env:CARGO_TARGET_AARCH64_LINUX_ANDROID_AR = $ar

Write-Host "==> 1/3 编译 openuu-core（arm64-v8a）。第一次会下载依赖，需要几十分钟。"
& cargo build --manifest-path (Join-Path $Root "Cargo.toml") -p openuu-core --release --target aarch64-linux-android
if ($LASTEXITCODE -ne 0) { throw "cargo 编译安卓核心失败" }

$srcLib = Join-Path $Root "target\aarch64-linux-android\release\libopenuu_core.a"
if (-not (Test-Path $srcLib)) { throw "没有生成 $srcLib" }
$jniDir = Join-Path $Root "apps\android\app\src\main\jniLibs-static\arm64-v8a"
New-Item -ItemType Directory -Force -Path $jniDir | Out-Null
Copy-Item -Force $srcLib (Join-Path $jniDir "libopenuu_core.a")

$sdkProp = $sdk.Replace('\', '\\')
Set-Content -Encoding ascii (Join-Path $Root "apps\android\local.properties") "sdk.dir=$sdkProp"

Write-Host "==> 2/3 Gradle 打包调试版 APK（arm64 真机）"
& gradle --no-daemon -p (Join-Path $Root "apps\android") -PopenuuPlay=false "-PopenuuAbis=arm64-v8a" assembleDebug
if ($LASTEXITCODE -ne 0) { throw "Gradle 打包失败" }

$apkSrc = Join-Path $Root "apps\android\app\build\outputs\apk\debug\app-debug.apk"
if (-not (Test-Path $apkSrc)) { throw "没有找到 $apkSrc" }
$outDir = Join-Path $Root "build"
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$apkDst = Join-Path $outDir "OpenUU-Android.apk"
Copy-Item -Force $apkSrc $apkDst
Write-Host "==> 安卓安装包: $apkDst"
Write-Host "    这是调试签名，装到自己的手机即可。正式签名不在这个脚本里。"
