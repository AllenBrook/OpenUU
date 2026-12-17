$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
$DestRoot = "\\nas.local\docker\openuu"
$Code = Join-Path $DestRoot "code"
$dataDir = Join-Path $DestRoot "data\coord"

if (-not (Test-Path $DestRoot)) {
    throw "访问不了 $DestRoot。先确认群晖开机，并且这台电脑能打开这个共享文件夹。"
}

New-Item -ItemType Directory -Force -Path $Code, $dataDir | Out-Null

Write-Host "==> 同步源码到 $Code"
Write-Host "    不拷贝 target、build、.git。data 目录不会被覆盖。"
& robocopy $Root $Code /MIR /R:2 /W:2 /NFL /NDL /NP `
    /XD target build .git node_modules .gradle .cxx jniLibs-static
$code = $LASTEXITCODE
if ($code -ge 8) { throw "robocopy 失败，退出码 $code" }

Copy-Item -Force (Join-Path $PSScriptRoot "群晖\docker-compose.yml") (Join-Path $DestRoot "docker-compose.yml")

Write-Host "==> 已放好"
Write-Host "    源码  $Code"
Write-Host "    数据  $dataDir"
Write-Host "    编排  $DestRoot\docker-compose.yml"
Write-Host "群晖上进入 /volume2/docker/openuu 后执行："
Write-Host "    sudo docker compose up -d --build openuu-coord iroh-relay"
