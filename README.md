# Bot 安装管理器（全平台）

一套脚本，在 **Android(Termux/ZeroTermux) / Linux / macOS / Windows(MSYS2) / WSL** 上装 QQ Bot，带协议端管理。

## 安装

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/huazhao698/bot-installer/main/install.sh)
# raw 有缓存时换：
bash <(curl -fsSL https://cdn.jsdelivr.net/gh/huazhao698/bot-installer@main/install.sh)
```

## 文件

- `bot-install.sh` —— 主脚本（全平台）
- `bots.conf` —— Bot 清单，脚本每次启动实时拉取；二进制支持按平台挑选
- `install.sh` —— 引导脚本，仓库优先、备用地址兜底
- `bot-install-termux.sh` —— 旧名兼容转发
- `.github/workflows/validate.yml` —— 每次 push 自动做语法与清单格式校验

## 平台适配

| 系统 | 包管理器 | 服务守护 |
| --- | --- | --- |
| Android / Termux | pkg | tmux / nohup |
| Debian / Ubuntu | apt | systemd |
| CentOS / RHEL / Fedora | dnf | systemd |
| Arch / Manjaro | pacman | systemd |
| Alpine | apk | 无 |
| macOS | brew | tmux / nohup |
| Windows / MSYS2 | pacman(msys) | 无 |

Linux 服务器上可以把已装 Bot 一键装成 systemd 服务（开机自启、崩溃自动拉起）。

## Bot 与协议端

Bot：TRSS-Yunzai、Miao-Yunzai、Yunzai-Bot、Adachi-BOT、Zhenxun、LittlePaimon、ZeroBot、go-cqhttp、Lagrange.OneBot。

协议端（主菜单 `p`）：go-cqhttp / Lagrange.OneBot / NapCat / Milky / Satori / ComWeChat / stdin，按平台真实可行性标注。

Bot 侧接入点（TRSS-Yunzai v3 实测）：`ws://127.0.0.1:2536/OneBotv11`，协议端反向连接。

## 清单格式

```
id|名称|类型|目录|仓库地址(;分隔)|二进制直链|说明
```

二进制直链支持多平台：`[linux-arm64]地址;[darwin-arm64]地址;[win-amd64]地址`，没匹配到就用第一个兜底。

## 命令

```bash
bash bot-install.sh --list          # 清单
bash bot-install.sh --check         # 平台与环境自检
bash bot-install.sh --verify        # 清单地址是否可用
bash bot-install.sh --update        # 刷新清单
bash bot-install.sh --self-update   # 更新脚本自身
```
