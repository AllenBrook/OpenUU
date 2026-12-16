# 自编译客户端与 NAS 部署

这台 Windows 只编译客户端。服务端放在 NAS 上：寻址服务用 NAS 的 Docker 按本仓库源码构建，中继和 Caddy 拉取对方已经发布的镜像。客户端安装自己编译出来的程序，服务器地址填 NAS。

## 1. 这台 Windows 要安装的程序

装完后重新打开命令行窗口，再双击脚本。脚本发现缺东西会停下来，不会编到一半才报缺编译器。

| 程序 | 用来编什么 | 安装要求 |
| :--- | :--- | :--- |
| Rustup | Windows 和安卓客户端 | 安装后选择默认稳定版。https://rustup.rs/ |
| 带 C++ 的 Visual Studio | Windows 客户端的 C++ 画面库 | 不限 2022。要有「使用 C++ 的桌面开发」。这台电脑的 2026 已具备，2019 没有 C++ 编译器 |
| .NET SDK | Windows 客户端 | 工程目标是 net8.0-windows。已有更高版本 SDK，并且装了 8.0 桌面目标包时不用再装 .NET 8 SDK |
| Go 1.27.4 或更新 | Windows 客户端里的可选 Tailscale 插件 | 官方 Windows 编译脚本每次都会编它。https://go.dev/dl/ |
| Python 3 | 同上，收集插件许可说明 | 这台电脑已经有 Python 3.10 的话不用再装 |
| Inno Setup 6 | 可选，生成 Windows 安装包 | 不装也能得到 `OpenUU.exe`。https://jrsoftware.org/isdl.php |
| Temurin JDK 21 | 安卓 | 装完把 `JAVA_HOME` 指到该 JDK 目录。https://adoptium.net/temurin/releases/?version=21 |
| Android Studio | 安卓 SDK | https://developer.android.com/studio |
| Gradle 8.14 | 安卓打包 | https://gradle.org/releases/ 把其中的 `bin` 加入 PATH |
| Docker Desktop | 不需要 | NAS 上已经有 Docker。Windows 上不要再装，以免影响 VirtualBox |

Android Studio 打开后，用 SDK Manager 安装下面四项，版本不要换成别的：

- Android SDK Platform 35
- Android SDK Build-Tools 35
- NDK 28.2.13676358
- CMake 3.22.1

用户环境变量 `ANDROID_HOME` 和 `ANDROID_SDK_ROOT` 都指向：

`C:\Android\Sdk`

改完环境变量后要新开一个窗口，再双击 BAT。

## 2. 三个编译脚本

都在本目录，双击即可。编译过程需要联网下载语言依赖。

| 脚本 | 产物 |
| :--- | :--- |
| `编译Windows.bat` | `build\OpenUU-Windows\OpenUU.exe`。装了 Inno Setup 时还有 `build\OpenUU-Windows-x64-Setup.exe` |
| `编译安卓.bat` | `build\OpenUU-Android.apk`。只编手机用的 arm64，调试签名，可直接装到自己的手机 |
| `编译服务端.bat` | 现在不用。服务端改在 NAS 上构建 |

## 3. 在 NAS 上部署

对方没有发布寻址服务的现成镜像。NAS 上要做两件事：用本仓库源码构建寻址服务 `openuu-coord`，并拉取对方的中继镜像 `n0computer/iroh-relay` 和 Caddy 镜像 `caddy:2-alpine`。在 NAS 上构建会自动对上 NAS 的 CPU，不用在 Windows 上交叉编译。

1. 把整个 OpenUU 仓库拷到 NAS，例如 `/volume1/docker/openuu`。SSH 里要能执行 `docker`。
2. 进入仓库的 `deploy` 目录，只构建并启动寻址和中继，不要启动 Caddy：

```bash
cd /volume1/docker/openuu/deploy
docker compose up -d --build openuu-coord iroh-relay
docker compose ps
curl http://127.0.0.1:8787/health
```

健康检查应返回 `"service":"openuu-coord"` 和 `"status":"ok"`。中继容器名是 `openuu-iroh-relay`，状态应为运行中。

上面这条命令会打开：

- 寻址：`8787/tcp`
- 中继：`3340/tcp`，另外还有官方编排里写好的 `3478/udp` 和 `7842/udp`

NAS 管理网页通常已经占用 80 和 443，所以这条命令不起 Caddy，避免抢端口。家里局域网用下面的地址即可。

要从外网用域名访问时，把域名解析到 NAS 的公网地址，在路由器转发 TCP `80`、`443`。确认这两口没有被管理界面占用后，在同一目录执行：

```bash
export OPENUU_COORD_DOMAIN=coord.你的域名
export OPENUU_RELAY_DOMAIN=relay.你的域名
docker compose up -d --build
```

这会多启动 Caddy。群晖如果没有 `docker compose` 命令，在「容器管理器 → 项目」里选择 `deploy/docker-compose.yml` 创建项目。第一次构建要带上源码目录，不能只拷这一个 yml。

## 4. 客户端怎么填

Windows 端和安卓端都安装第 2 节编译出来的文件。打开 **网络与日志**：

- 设备码寻址：`http://NAS的局域网IP:8787`
- 自建中继：`http://NAS的局域网IP:3340`
- 取消「保留全球公共节点作为终极兜底」

控制端和被控端填同一套地址。取消公共节点之后，程序不会再去连官方寻址和官方中继。两端在同一局域网时，仍然可以直接发现，不经过 NAS。

用了域名和 Caddy 之后，把上面两个地址换成 `https://coord.你的域名` 和 `https://relay.你的域名`。

## 5. 以后更新

1. 在本仓库执行同步原仓库。外发审查有问题时先停下，等拍板后再合入。
2. 合入之后重新双击这三个 BAT。
3. 用新的 `OpenUU.exe` 和新的 APK 换掉已经安装的客户端。
4. 把更新后的仓库再同步到 NAS，在 `deploy` 目录执行 `docker compose up -d --build openuu-coord iroh-relay`。寻址服务的设备登记在 Docker 卷里，重新构建不会清掉已登记的设备。
