# 手机 Bot 安装管理器

Termux / ZeroTermux 上的 Bot 一键安装脚本，支持 9 种 Bot，安装过程可选协议端，装完自动生成《使用教程.txt》。

## 文件说明

- `bots.conf` —— Bot 清单（**本仓库的核心**）。安装脚本每次启动都会拉取本文件，所以改地址不用改脚本、不用重装。
- `bot-install-termux.sh` —— 安装脚本本体（上传后可享受永久 raw 链接，并可用 `--self-update` 自动升级）。

## 清单格式

每行一个 Bot，`#` 开头为注释：

```
id|名称|类型|目录|仓库地址(多个用 ; 分隔)|二进制直链|说明
```

类型取值：`node` / `py` / `go` / `plugin` / `bin`。

新增一个 Bot：在 `bots.conf` 末尾加一行，提交即可。手机端下次启动脚本自动生效。

## 脚本用法

```bash
curl -fL -o bot-install-termux.sh https://raw.githubusercontent.com/huazhao698/bot-installer/main/bot-install-termux.sh
bash bot-install-termux.sh

bash bot-install-termux.sh --list          # 查看清单
bash bot-install-termux.sh --check         # 环境自检
bash bot-install-termux.sh --verify        # 检测清单里地址是否都活着
bash bot-install-termux.sh --update        # 手动刷新清单
bash bot-install-termux.sh --self-update   # 拉取本仓库最新脚本
```

## 说明

- 脚本不依赖任何云端服务，所有安装动作都在手机上完成。
- 清单拉取失败时退回本地缓存，再退回脚本内置默认清单，断网也能打开菜单。
