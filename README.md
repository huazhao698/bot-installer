# 手机 Bot 安装管理器

Termux / ZeroTermux 上的 Bot 一键安装脚本：多 Bot 安装、多端协议接入、装完自动生成《使用教程.txt》。

## 文件说明

- `bots.conf` —— Bot 清单（**核心**）。脚本每次启动都拉取本文件，改地址不用改脚本。
- `install.sh` —— 引导脚本，优先从本仓库取主脚本，取不到回退备用地址。
- `bot-install-termux.sh` —— 主脚本本体（上传后可用 `--self-update` 自动升级）。

## 安装

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/huazhao698/bot-installer/main/install.sh)
# raw 有缓存时换 jsDelivr：
bash <(curl -fsSL https://cdn.jsdelivr.net/gh/huazhao698/bot-installer@main/install.sh)
```

## 能装什么

Bot：TRSS-Yunzai、Miao-Yunzai、Yunzai-Bot、Adachi-BOT、Zhenxun、LittlePaimon、ZeroBot、go-cqhttp、Lagrange.OneBot。

协议端（主菜单 `p`）：

- go-cqhttp —— Termux 原生可用，静态二进制，手机直接能跑
- Lagrange.OneBot —— .NET 自包含，需 proot（glibc）
- NapCat —— 需 Linux 版 QQ，手机装不了，给替代方案
- Milky / Satori —— 自动写入 TRSS-Yunzai 的 `config/config/*.yaml`
- ComWeChat 微信 —— 需 Windows，手机不支持
- stdin —— 终端里直接调试，零配置

Bot 侧接入点（TRSS-Yunzai v3 实测）：`ws://127.0.0.1:2536/OneBotv11`，协议端反向连接。

## 清单格式

```
id|名称|类型|目录|仓库地址(多个用 ; 分隔)|二进制直链|说明
```

类型：`node` / `py` / `go` / `plugin` / `bin`。新增 Bot 在 `bots.conf` 末尾加一行即可，手机端下次启动自动生效。

## 命令

```bash
bash bot-install-termux.sh --list          # 查看清单
bash bot-install-termux.sh --check         # 环境自检
bash bot-install-termux.sh --verify        # 检测清单地址是否可用
bash bot-install-termux.sh --update        # 刷新清单
bash bot-install-termux.sh --self-update   # 更新脚本自身
```

## 说明

- 不依赖任何云端服务，安装动作全在手机上完成。
- 清单拉取失败先退本地缓存，再退脚本内置默认，断网也能开菜单。
