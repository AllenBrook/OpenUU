$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot

function Add-PathFront([string]$Dir) {
    if ($Dir -and (Test-Path $Dir)) {
        $env:PATH = $Dir + ";" + $env:PATH
    }
}

Add-PathFront "$env:USERPROFILE\.cargo\bin"
Add-PathFront "$env:USERPROFILE\.dotnet"
Add-PathFront "C:\Program Files\Go\bin"

$missing = @()
foreach ($name in @("cargo", "rustc", "dotnet", "go", "python")) {
    if (-not (Get-Command $name -ErrorAction SilentlyContinue)) { $missing += $name }
}
if ($missing.Count -gt 0) {
    throw "缺少命令: $($missing -join ', ')。先按 本地构建\NAS部署说明书.md 第 1 节安装，然后重新打开这个窗口。"
}

$desktopRef = Get-ChildItem "C:\Program Files\dotnet\packs\Microsoft.WindowsDesktop.App.Ref" -Directory -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -like "8.*" } |
    Select-Object -First 1
if (-not $desktopRef) {
    throw "没有 .NET 8 的 Windows 桌面目标包，无法编译 net8.0-windows。已安装的 SDK:`n$(& dotnet --list-sdks)"
}

$vswhere = Join-Path ${env:ProgramFiles(x86)} "Microsoft Visual Studio\Installer\vswhere.exe"
if (-not (Test-Path $vswhere)) {
    throw "没有找到 Visual Studio Installer。"
}
$vsInstall = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath | Select-Object -First 1
if (-not $vsInstall) {
    throw "已安装的 Visual Studio 里没有 C++ 编译器。请在带 C++ 的那一套里勾选「使用 C++ 的桌面开发」。"
}
Write-Host "==> 使用 C++ 编译器: $vsInstall"
$vcvars = Join-Path $vsInstall "VC\Auxiliary\Build\vcvars64.bat"
if (-not (Test-Path $vcvars)) { throw "没有找到 $vcvars" }

Write-Host "==> 载入 MSVC x64 环境"
$vcCmd = Join-Path $env:TEMP "openuu-vcvars64.cmd"
Set-Content -Encoding ascii -Path $vcCmd -Value "@echo off`r`ncall `"$vcvars`" >nul`r`nif errorlevel 1 exit /b 1`r`nset"
$vcEnv = cmd /c $vcCmd
if ($LASTEXITCODE -ne 0) { throw "vcvars64 执行失败" }
$vcEnv | ForEach-Object {
    $i = $_.IndexOf("=")
    if ($i -gt 0) {
        Set-Item -Path ("env:" + $_.Substring(0, $i)) -Value $_.Substring($i + 1)
    }
}
if (-not (Get-Command cl.exe -ErrorAction SilentlyContinue)) {
    throw "vcvars64 之后仍然没有 cl.exe。"
}

Write-Host "==> 开始编译 Windows 客户端。第一次会下载 Rust 依赖，需要几十分钟。"
& (Join-Path $Root "scripts\build-windows.ps1")
if ($LASTEXITCODE -ne 0) { throw "Windows 编译失败，退出码 $LASTEXITCODE" }

Write-Host "==> Windows 客户端在 build\OpenUU-Windows\OpenUU.exe"
