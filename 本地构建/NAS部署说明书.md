# 自编译客户端与 NAS 部署

这台 Windows 只编译客户端。服务端放在 NAS 上：寻址服务用 NAS 的 Docker 按本仓库源码构建，中继和 Caddy 拉取对方已经发布的镜像。客户端安装自己编译出来的程序，服务器地址填 NAS。

## 1. 这台 Windows 要安装的程序

装完后重新打开命令行窗口，再双击脚本。脚本发现缺东西会停下来，不会编到一半才报缺编译器。

| 程序                    | 用来编什么                        | 安装要求                                                                         |
| :-------------------- | :--------------------------- | :--------------------------------------------------------------------------- |
| Rustup                | Windows 和安卓客户端               | 安装后选择默认稳定版。https://rustup.rs/                                                |
| 带 C++ 的 Visual Studio | Windows 客户端的 C++ 画面库         | 不限 2022。要有「使用 C++的桌面开发」。这台电脑的 2026 已具备，2019 没有 C++ 编译器                       |
| .NET SDK              | Windows 客户端                  | 工程目标是 net8.0-windows。已有更高版本 SDK，并且装了 8.0 桌面目标包时不用再装 .NET 8 SDK               |
| Go 1.27.4 或更新         | Windows 客户端里的可选 Tailscale 插件 | 官方 Windows 编译脚本每次都会编它。https://go.dev/dl/                                     |
| Python 3              | 同上，收集插件许可说明                  | 这台电脑已经有 Python 3.10 的话不用再装                                                   |
| Inno Setup 6          | 可选，生成 Windows 安装包            | 不装也能得到 `OpenUU.exe`。https://jrsoftware.org/isdl.php                          |
| Temurin JDK 21        | 安卓                           | 装完把 `JAVA_HOME` 指到该 JDK 目录。https://adoptium.net/temurin/releases/?version=21 |
| Android Studio        | 安卓 SDK                       | https://developer.android.com/studio                                         |
| Gradle 8.14           | 安卓打包                         | https://gradle.org/releases/ 把其中的 `bin` 加入 PATH                              |
| Docker Desktop        | 不需要                          | NAS 上已经有 Docker。Windows 上不要再装，以免影响 VirtualBox                                |

Android Studio 打开后，用 SDK Manager 安装下面四项，版本不要换成别的：

- Android SDK Platform 35
- Android SDK Build-Tools 35
- NDK 28.2.13676358
- CMake 3.22.1

用户环境变量 `ANDROID_HOME` 和 `ANDROID_SDK_ROOT` 都指向：

`C:\Android\Sdk`

改完环境变量后要新开一个窗口，再双击 BAT。

## 2. 这台电脑上的脚本

都在本目录，双击即可。编译过程需要联网下载语言依赖。

| 脚本 | 产物 |
| :--- | :--- |
| `编译Windows.bat` | `build\OpenUU-Windows\OpenUU.exe`。装了 Inno Setup 时还有 `build\OpenUU-Windows-x64-Setup.exe` |
| `编译安卓.bat` | `build\OpenUU-Android.apk`。只编手机用的 arm64，调试签名，可直接装到自己的手机 |
| `同步源码到群晖.bat` | 把源码拷到 `\\nas.local\docker\openuu\code`，并写好根目录的 `docker-compose.yml`。不覆盖 `data` |

## 3. 在群晖上部署

`\\nas.local\docker\openuu` 是这台服务的根目录。源码在 `code`，数据在 `data`。寻址服务的设备登记写在 `data\coord`，更新源码不会清掉它。

1. 在这台 Windows 上双击 `同步源码到群晖.bat`。
2. 群晖「控制面板 → 终端机和 SNMP」启用 SSH。Windows 命令行执行 `ssh 你的群晖用户名@nas.local`，然后：

```bash
cd /volume2/docker/openuu
sudo docker compose up -d --build openuu-coord iroh-relay
sudo docker compose ps
curl http://127.0.0.1:8787/health
```

没有 `docker compose` 时，把空格换成短横线：`sudo docker-compose up -d --build openuu-coord iroh-relay`。

健康检查应返回 `"service":"openuu-coord"` 和 `"status":"ok"`。中继容器名是 `openuu-iroh-relay`。这条命令打开寻址 `8787/tcp`，以及中继 `3340/tcp`、`3478/udp`、`7842/udp`。不起 Caddy，避免占用群晖管理页用的 80 和 443。

## 4. 客户端怎么填

Windows 端和安卓端都安装第 2 节编译出来的文件。打开 **网络与日志**：

- 设备码寻址：`http://NAS的局域网IP:8787`
- 自建中继：`http://NAS的局域网IP:3340`
- 取消「保留全球公共节点作为终极兜底」

控制端和被控端填同一套地址。取消公共节点之后，程序不会再去连官方寻址和官方中继。两端在同一局域网时，仍然可以直接发现，不经过 NAS。

用了域名和 Caddy 之后，把上面两个地址换成 `https://coord.你的域名` 和 `https://relay.你的域名`。

## 5. 以后更新

1. 在本仓库执行同步原仓库。外发审查有问题时先停下，等拍板后再合入。
2. 合入之后重新双击 `编译Windows.bat` 和 `编译安卓.bat`。
3. 用新的 `OpenUU.exe` 和新的 APK 换掉已经安装的客户端。
4. 双击 `同步源码到群晖.bat`，再到群晖的 `/volume2/docker/openuu` 执行 `sudo docker compose up -d --build openuu-coord iroh-relay`。设备登记在 `data/coord`，重新构建不会清掉。
