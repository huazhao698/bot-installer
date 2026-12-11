# bot-installer · QQ Bot 全平台安装管理器

一个脚本，把 QQ Bot 和协议端在**手机 / 电脑 / 服务器**上装好、配好、跑起来。

支持平台：**Android(Termux/ZeroTermux) · Linux(Debian/Ubuntu/CentOS/Fedora/Arch/Alpine/openSUSE) · macOS · Windows(MSYS2) · WSL · Docker**

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/huazhao698/bot-installer/main/install.sh)
```

> 国内网络若拉不动 raw，用备用入口：
> `bash <(curl -fsSL https://ghproxy.net/https://raw.githubusercontent.com/huazhao698/bot-installer/main/install.sh)`

---

## 一分钟上手

| 平台 | 前置 | 命令 |
|---|---|---|
| Android / ZeroTermux | 无 | 同上 |
| Debian / Ubuntu | `sudo apt install -y curl` | 同上 |
| CentOS / Fedora | `sudo dnf install -y curl` | 同上 |
| Arch | `sudo pacman -S --needed curl` | 同上 |
| Alpine | `apk add bash curl` | 同上 |
| macOS | 装好 Homebrew | 同上 |
| Windows | 装 [MSYS2](https://www.msys2.org/)，打开 **MINGW64** 终端 | 同上 |
| WSL | `sudo apt install -y curl` | 同上 |

装完会得到一个命令 **`hzab`**（`botm` 是等价旧名），以后任意目录输 `hzab` 就回到菜单；
已经装过的 Bot 会标 `[已安装]`，选编号直接进启停菜单（前台/后台启动、看输出、看教程、装服务、重装、删除）。

---

## 内置 Bot（10 个）

| # | 名称 | 类型 | 说明 |
|---|---|---|---|
| 1 | TRSS-Yunzai | Node | 官方维护，插件生态最好 |
| 2 | Miao-Yunzai | Node | 喵版，自带 icqq 可直接登录 |
| 3 | Yunzai-Bot | Node | 初代版本 |
| 4 | Adachi-BOT | Node/TS | TypeScript，启动略慢 |
| 5 | Zhenxun | Python | 需 PostgreSQL，较重 |
| 6 | LittlePaimon | 插件 | 挂在已有 Bot 下 |
| 7 | ZeroBot | Go | 框架，需自写 main.go |
| 8 | go-cqhttp | 二进制 | QQ 协议端，全平台静态二进制 |
| 9 | Lagrange.OneBot | 二进制 | QQ 协议端，.NET 自包含 |
| 10 | ZeroBot-Plugin | Go 成品 | 自带 main.go，编译完直接跑 |

清单不写死在脚本里：每次启动从仓库 `bots.conf` 实时拉取，作者更新地址你这边自动跟上。

---

## 它会替你做的事

- **自动装依赖**：git / node / pnpm / python / go / redis / unzip，按平台映射包名
- **Node 版本兜底**：系统源只给 Node 10/12 时（CentOS 7、Debian 11），自动装官方 LTS 到 `~/.local/node`
- **redis 自启**：Yunzai 系没 redis 会直接退出，脚本负责装好并拉起，启动脚本里也带守卫
- **镜像回退**：npm 失败自动切 npmmirror，pip 失败切清华源，GitHub 失败走 ghproxy
- **按平台挑二进制**：go-cqhttp 9 种资产、Lagrange 6 种，绝不乱装别的架构
- **生成启动脚本**：`run.sh`（给服务用）+ `start.sh`（给人用）
- **生成教程**：每个 Bot 目录里都有《使用教程.txt》，命令按你当前系统生成
- **服务器常驻**：Linux 上可一键装成 systemd 服务（开机自启 + 崩溃重启）
- **协议端接入**：go-cqhttp / Lagrange 配置直接写好，Milky / Satori 注入 Bot 侧配置

---

## 菜单

```
1~10  选择 Bot（已装的会标 [已安装]，再选进入管理）
p     协议端管理：go-cqhttp / Lagrange / Milky / Satori / 链路自检
l     查看清单（类型、目录、说明）
u     刷新清单
c     环境自检（系统、包管理、服务、Node 版本、关键命令）
0     退出
```

Bot 管理菜单：前台启动 / 后台启动 / 更新代码与依赖 / 看输出 / 协议端 / 看启动脚本 / 看教程 / 装成系统服务 / 删除。

---

## 命令行参数

```bash
hzab                             # 菜单（= bash bot-install.sh）
bash bot-install.sh              # 菜单
bash bot-install.sh --install 8 --qq 123456789
                                 # 一条命令直接装（自动确认，go-cqhttp 会顺带写好配置）
bash bot-install.sh --list       # 清单
bash bot-install.sh --check      # 环境自检
bash bot-install.sh --verify     # 检查清单里所有地址是否还活着
bash bot-install.sh --update     # 刷新清单
bash bot-install.sh --self-update# 更新脚本自身
DRYRUN=1 bash bot-install.sh     # 只打印将执行什么，不真装
BOTM_MANIFEST=/path/bots.conf    # 用本地清单
```

`--install` 也接受名字：`--install TRSS-Yunzai`、`--install ZeroBot-Plugin`。

---

## 协议端关系（重要）

TRSS-Yunzai v3 之后**没有 `#登录` 了**，QQ 登录交给协议端：

- TRSS-Yunzai 自己是 **WebSocket 服务端**，监听 `2536`
- 启动日志会打印：`连接地址：ws://localhost/[GSUIDCore,OPQBot,ComWeChat,OneBotv11]`
- 所以协议端要**反向连接**到 `ws://127.0.0.1:2536/OneBotv11`
- 不是让 Bot 去连 6700（那是 ZeroBot 的默认端口）

手机端能用的协议端只有 **go-cqhttp**；Lagrange 依赖 glibc，Termux 里要进 proot；NapCat 需要 Linux QQ，手机上装不了。

---

## 常见问题

**Q：跑起来卡住 / 很慢？**
首次要联网装 node、redis、拉依赖，慢是正常的。脚本会把每一步打到屏幕并写进 `~/.bots/install.log`。

**Q：Yunzai 启动报 Redis 连接错误？**
没装 redis。脚本安装时会自动处理；手动补：`pkg install redis`（Termux）或 `sudo apt install redis-server`，再 `redis-server --daemonize yes`。

**Q：Termux 里 pnpm 报"无效的软件包架构"？**
不要用 `pacman -S pnpm`。Arch 源里的 pnpm 只有 x86_64。脚本统一用 `npm i -g pnpm`。

**Q：Windows 下用哪个终端？**
必须是 MSYS2 的 **MINGW64**，不要用 cmd / PowerShell。

**Q：脚本会不会哪天就不能用了？**
脚本本体保存在 `~/.bots/installer.sh`，离线也能跑。Bot 地址不写在脚本里，走 `bots.conf`，作者换地址只改清单即可。

---

## 目录约定

```
~/.bots/
├── installer.sh     脚本本体（hzab / botm 指向它）
├── bots.conf        清单缓存
├── install.log      安装日志
├── current.conf     最近安装的 Bot
└── 协议端-xxx-教程.txt
~/TRSS-Yunzai/  …   各 Bot 目录（含 run.sh / start.sh / 使用教程.txt）
```

---

## 仓库构成

| 文件 | 作用 |
|---|---|
| `install.sh` | 引导脚本：下载并校验主脚本后执行 |
| `bot-install.sh` | 主脚本（全部逻辑） |
| `bots.conf` | Bot 清单（运行时实时拉取） |
| `bot-install-termux.sh` | 兼容转发（老链接仍可用） |
| `hzab`（安装后生成） | 菜单入口命令，落在 `$PREFIX/bin` 或 `~/.local/bin` |
| `.github/workflows/validate.yml` | push 时校验语法与清单格式 |

清单格式：

```
id|名称|类型|目录|仓库地址(;分隔多源)|二进制直链|说明
```
二进制直链支持按平台挑：`[linux-arm64]地址;[win-amd64]地址;…`，标签不匹配会明确报错，不会乱装。

---

## 已知边界

- Windows 的"后台启动"走 VBS 新窗口，关掉终端不影响；系统服务只有 Linux 有（Windows 用计划任务更合适）
- macOS 没做 launchd 守护，长期跑建议 `tmux`
- Zhenxun 需要 PostgreSQL + playwright，手机能跑但很吃资源，脚本只负责装好并提示你建库
- NapCat / ComWeChat 在手机端确实装不了，菜单里给的是替代路线而不是假安装

MIT