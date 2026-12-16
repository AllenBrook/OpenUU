$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot

# NAS 是 ARM（uname -m 显示 aarch64）时，把下一行改成 linux/arm64 再重新编译。
$NasPlatform = "linux/amd64"

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    throw "本机不使用 Docker Desktop，这个脚本不会在 Windows 上编译服务端。请把仓库拷到 NAS，按 本地构建\NAS部署说明书.md 第 3 节构建。"
}
& docker version | Out-Host
if ($LASTEXITCODE -ne 0) {
    throw "Docker 没有跑起来。先打开 Docker Desktop，等它显示正在运行后再编译。"
}

Write-Host "==> 为目标平台 $NasPlatform 编译寻址服务 openuu-coord"
& docker build --platform $NasPlatform -f (Join-Path $Root "deploy\Dockerfile.coord") -t openuu-coord:local $Root
if ($LASTEXITCODE -ne 0) { throw "openuu-coord 镜像编译失败" }

Write-Host "==> 拉取同一平台的中继镜像和 Caddy 镜像"
& docker pull --platform $NasPlatform n0computer/iroh-relay:latest
if ($LASTEXITCODE -ne 0) { throw "拉取 iroh-relay 失败" }
& docker pull --platform $NasPlatform caddy:2-alpine
if ($LASTEXITCODE -ne 0) { throw "拉取 caddy 失败" }

$dest = Join-Path $Root "build\server"
New-Item -ItemType Directory -Force -Path $dest | Out-Null
Copy-Item -Force (Join-Path $PSScriptRoot "nas\docker-compose.yml") (Join-Path $dest "docker-compose.yml")
Copy-Item -Force (Join-Path $Root "deploy\Caddyfile") (Join-Path $dest "Caddyfile")

$tar = Join-Path $dest "openuu-nas-images.tar"
if (Test-Path $tar) { Remove-Item -Force $tar }
Write-Host "==> 导出镜像包 $tar"
& docker save -o $tar openuu-coord:local n0computer/iroh-relay:latest caddy:2-alpine
if ($LASTEXITCODE -ne 0) { throw "docker save 失败" }

Write-Host "==> 服务端部署包已放在 build\server"
Write-Host "    把这个目录整个拷到 NAS，然后按 本地构建\NAS部署说明书.md 第 3 节操作。"
