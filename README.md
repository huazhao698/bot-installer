# bot-installer · QQ Bot 全平台安装管理器

**v8.5.0**（BUILD 20261230a）· 一条命令，把 QQ Bot 和协议端在**手机 / 电脑 / 服务器**上装好、配好、跑起来。

支持平台：**Android(Termux / ZeroTermux) · Linux(Debian / Ubuntu / CentOS / Fedora / RHEL / Arch / Alpine / openSUSE) · macOS · Windows(MSYS2) · WSL · Docker 容器内**

```bash
bash <(curl -fsSL https://cdn.jsdelivr.net/gh/huazhao698/bot-installer@main/i)
```

> **这一条就是全部**：手机（Termux / ZeroTermux）、电脑、服务器通用，国内网络不用挂代理、不用换链接。`i` 是仓库里 `install.sh` 的同内容短路径别名（同一个引导脚本，只是文件名更短好敲），经 jsDelivr CDN 直出；装到本机后，后续拉取主脚本和更新由脚本内部自动多源轮询（raw → gh-proxy → ghproxy.mihomo.me → jsDelivr），全失败才报错；也可用 `hzab --config gh_mirror <镜像>` 固定优先源。
>
> 等价写法（路径更长，效果完全一样）：`bash <(curl -fsSL https://cdn.jsdelivr.net/gh/huazhao698/bot-installer@main/install.sh)`。
>
> 说明：`cdn.jsdelivr.net` 偶发抽风时，把命令里的 `cdn.jsdelivr.net` 换成 `fastly.jsdelivr.net` 或 `gcore.jsdelivr.net`，其余不变即可。jsDelivr 对 `@main` 有分钟级缓存，刚发版的几分钟内可能拿到上一版；入口会按 `version` 里的 md5 逐字节校验，对不上会自动换源，也可以装好后 `hzab --self-update` 强制刷新。
>
> <details><summary>备用：raw 直连 / 五镜像兜底（一般用不到）</summary>
>
> GitHub raw 直连（部分国内线路会 `curl: (7) Connection refused` 或 `(35) Connection reset by peer`）：
> ```bash
> bash <(curl -fsSL https://raw.githubusercontent.com/huazhao698/bot-installer/main/install.sh)
> ```
> 五镜像依次尝试（Termux 上没有 `/tmp`，所以落盘到 `$TMPDIR` 或 `$HOME`）：
> ```bash
> f="${TMPDIR:-$HOME}/hzab.sh"; for u in https://raw.githubusercontent.com/huazhao698/bot-installer/main/install.sh https://gh-proxy.com/https://raw.githubusercontent.com/huazhao698/bot-installer/main/install.sh https://cdn.jsdelivr.net/gh/huazhao698/bot-installer@main/install.sh https://gcore.jsdelivr.net/gh/huazhao698/bot-installer@main/install.sh https://fastly.jsdelivr.net/gh/huazhao698/bot-installer@main/install.sh; do curl -fsSL --connect-timeout 6 --max-time 60 "$u" -o "$f" && break; done; bash "$f"
> ```
>
> </details>

装完会得到一个命令 **`hzab`**（`botm` 为等价旧名）。此后任意目录输 `hzab` 就回到菜单；已装过的 Bot 带 `[已安装]` 标记，选中即进启停菜单。

---

## 一分钟上手

| 平台 | 前置 | 说明 |
|---|---|---|
| Android / ZeroTermux | 无 | 建议先给存储权限，部分 Bot 要读写文件 |
| Debian / Ubuntu | `sudo apt install -y curl` | 无 sudo 时脚本会报缺失依赖 |
| CentOS / Fedora / RHEL | `sudo dnf install -y curl` | 自动 `dnf` → `yum` 回退 |
| Arch / Manjaro | `sudo pacman -S --needed curl` | — |
| Alpine | `apk add bash curl` | 脚本依赖 bash 特性 |
| openSUSE | `sudo zypper install -y curl` | — |
| macOS | 先装 Homebrew | 未装 brew 时依赖装不上 |
| Windows | 装 [MSYS2](https://www.msys2.org/)，必须用 **MINGW64** 终端 | 不要用 cmd / PowerShell |
| WSL | `sudo apt install -y curl` | 与 Debian 同一套流程 |
| Docker | 镜像内有 `bash curl git` | 在容器内直接跑，无需额外适配 |

---

## 三种用法

**1. 菜单交互（推荐给手机）**

```bash
hzab
```

```
1~10  选 Bot（已装标 [已安装]，选中直接进启停菜单）
p     协议端管理：go-cqhttp / Lagrange / NapCat / Milky / Satori / 微信 / stdin 调试 + 链路自检
m     设置与备份：镜像源 / npm·pip 源 / 崩溃自动重启 / 备份恢复
l     查看清单（类型、目录、说明）
u     刷新清单
c     环境自检（系统、包管理、服务、Node 版本、关键命令）
0     退出
```

Bot 启停菜单：`1` 前台启动 · `2` 后台启动 · `3` 更新代码与依赖 · `4` 看运行输出 · `5` 协议端 · `6` 看启动脚本 · `7` 看教程 · `8` 装成 systemd 服务 · `s` 实时状态 · `b` 备份这个 Bot · `9` 重新安装 · `d` 删除。

**2. 一条命令直接装（全自动确认）**

```bash
hzab --install 8 --qq 123456789          # 装 go-cqhttp，并顺带写好反向 WS 配置
hzab --install TRSS-Yunzai               # 也可以用名字
hzab --install 10 --qq 123456789         # 装 ZeroBot-Plugin（会 go generate + 编译）
```

`--qq` 只对协议端类（go-cqhttp / Lagrange）生效，直接写进配置；`--password` 可选，留空就扫码登录。

**3. 命令行参数**

```bash
bash bot-install.sh --list         # 查看支持的 Bot
bash bot-install.sh --check        # 环境自检
bash bot-install.sh --verify       # 逐个探测清单里的下载地址是否还活着
bash bot-install.sh --update       # 只刷新清单
bash bot-install.sh --self-update  # 更新脚本自身（五源 + md5/语法校验，不降级）
bash bot-install.sh --uninstall 8  # 删掉某个 Bot（含目录），支持编号或名称
bash bot-install.sh --backup 1     # 备份某个 Bot（--backup all 备份全部已安装的）
bash bot-install.sh --backups      # 查看备份列表
bash bot-install.sh --restore 1    # 从最近备份恢复（也支持指定备份文件名）
bash bot-install.sh --config       # 查看持久化设置；--config <键> <值> 修改
bash bot-install.sh --version
bash bot-install.sh --help
```

---

## 内置 Bot（10 个）

| # | 名称 | 类型 | 装完怎么用 | 说明 |
|---|---|---|---|---|
| 1 | TRSS-Yunzai | Node | 启动后由协议端反向连 2536 | 官方维护，插件生态最好，手机首选 |
| 2 | Miao-Yunzai | Node | 自带 icqq，聊天里 `#登录` | 喵版 Yunzai，中文文档完整 |
| 3 | Yunzai-Bot | Node | 改 config.yaml 后启动扫码 | 初代版本，更新较少 |
| 4 | Adachi-BOT | Node/TS | `pnpm start`，需 ts-node | TypeScript，安装较重 |
| 5 | Zhenxun | Python | 需先建 PostgreSQL | 功能全，但很吃资源 |
| 6 | LittlePaimon | Python | 独立 NoneBot2 机器人，需另接协议端 | 原神多功能机器人；依赖锁老版本，**需 Python 3.10/3.11**（3.12 装不上，脚本会自动挑低版本） |
| 7 | ZeroBot | Go 框架 | 自写 main.go 再编译 | 只有框架，无成品入口 |
| 8 | go-cqhttp | 二进制 | 菜单 p 写配置后扫码 | QQ 协议端，静态二进制，手机可直接跑 |
| 9 | Lagrange.OneBot | 二进制 | 需 proot（glibc） | QQ 协议端，.NET 自包含 |
| 10 | ZeroBot-Plugin | Go 成品 | 编译完 `./bot` 直接跑 | 自带 main.go，开箱即用 |

清单不写死在脚本里：**每次启动从仓库 `bots.conf` 实时拉取**，作者更新下载地址，你这边自动跟上。

---

## 协议端（接 QQ / 多平台）

| 菜单项 | 协议端 | 手机端可行性 | 脚本会做什么 |
|---|---|---|---|
| 1 | go-cqhttp | 原生可用 | 写 `config.yml`：Yunzai 反向连 2536，ZeroBot 系正向 WS 6700 |
| 2 | Lagrange.OneBot | 需 proot | 写 `appsettings.json`，同样反向连 2536 |
| 3 | NapCat | 装不了（要 Linux QQ） | 给替代路线：电脑/服务器跑，手机连它的 IP |
| 4 | Milky | 只配 Bot 侧 | 开 `enable`、写 host/port（默认 3000） |
| 5 | Satori | 只配 Bot 侧 | 开 `enable`、写 5140 的 HTTP/WS 端点 |
| 6 | ComWeChat 微信 | 手机不支持 | 说明为何不行 + 可行的中转方案 |
| 7 | stdin 调试 | 零配置 | 终端里直接跟 Bot 说话，用来排除 Bot 自身问题 |
| 8 | 链路自检 | — | 探 Bot 端口、看 go-cqhttp 是否在跑、列出已写配置 |

**端口关系（最容易搞混的一点）**

- TRSS-Yunzai v3 起自己是 **WebSocket 服务端**，监听 `2536`，启动日志会打印
  `连接地址：ws://localhost/[GSUIDCore,OPQBot,ComWeChat,OneBotv11]`
- 所以协议端要**反向连** `ws://127.0.0.1:2536/OneBotv11`
- `6700` 是 ZeroBot 系的老默认端口，两者别混
- v3 之后**没有 `#登录` 了**，QQ 登录完全交给协议端

---

## 每个 Bot 目录里会生成什么

```
~/TRSS-Yunzai/
├── run.sh           实际启动命令（服务调用它，Yunzai 系带 redis 守卫，自带崩溃自动重启看门狗）
├── start.sh         给人用的入口：跑完不关窗口，退出码会显示出来
└── 使用教程.txt     按你当前系统渲染的分步教程
```

- `使用教程.txt` 覆盖「确认环境 → 启动 → 接协议端 → 验证 → 装插件 → 常见问题」，命令按平台生成（不会出现 Termux 的 `pkg` 跑到 Ubuntu 上）。
- 协议端的接入教程另存在 `~/.bots/协议端-xxx-教程.txt`。
- Windows/MSYS2 后台启动会额外生成 `后台启动.vbs`，双击即在独立窗口常驻。

---

## 脚本替你处理的坑

- **依赖自动装**：git / node / pnpm / python / go / redis / unzip / tar，按平台映射包名（含 Termux、MSYS2 的 `mingw-w64-*`）
- **Node 版本兜底**：系统源只给 10/12（CentOS 7、Debian 11）时，自动下载官方 LTS 到 `~/.local/node` 并写进启动脚本 PATH
- **redis 硬依赖**：Yunzai 系没 redis 会 `spawn redis-server ENOENT` 后直接退出；脚本负责装好、拉起，并在 `run.sh` 里留守卫
- **镜像回退**：pnpm 失败切 `registry.npmmirror.com`，pip 失败切清华源，GitHub 直连失败依次切 gh-proxy.com、ghproxy.mihomo.me、jsDelivr；也可在设置里固定优先源或填自定义模板
- **崩溃自动重启（看门狗）**：`run.sh` 里 `while` 守护 Bot 进程，异常退出后按 3s→6s→…→60s 退避自动拉起（连跑 30 秒以上重新从 3s 计），`hzab stop` / Ctrl+C 会先落 `.stop` 标记正常退出、不再误重启；可用 `hzab --config auto_restart 0` 关闭（每次启停即时生效，无需重装）
- **一键备份 / 恢复**：`--backup` 把 Bot 目录打包到 `~/.bots/backups/`（自动跳过 `node_modules`、`.venv`、`venv`、`__pycache__`、日志），默认每个 Bot 保留最近 5 份；`--restore` 先停进程、校验归档路径安全（拒绝绝对路径 / `..` / 多顶层目录）、解压后原子替换，失败自动回滚旧目录，原来在跑的会重新拉起
- **持久化设置**：`~/.bots/settings.conf` 保存 `gh_mirror`、`npm_registry`、`pip_index`、`auto_restart`、`keep_backups`，`hzab config` 或菜单 `m` 随时改，下载 / 装依赖 / 启停立即生效
- **资产按平台挑**：go-cqhttp 9 种、Lagrange 6 种；标签对不上就**明确报错**，绝不乱装别的架构
- **pnpm 只走 npm**：`npm i -g pnpm`，从不用系统包管理器装（Arch 源里的 pnpm 只有 x86_64，Termux 会报“无效的软件包架构”）
- **Lagrange 解压整理**：包内嵌 `bin/Release/net9.0/.../publish/`，脚本把可执行文件那层平铺到目录顶层，避免找不到 `appsettings.json`
- **ZeroBot-Plugin 编译**：有 `//go:generate` 就先 `go generate`，否则会报 `no matching files found`
- **重装不毁旧装**：代码先克隆到 `~/.bots/.clone.*`，成功后才替换旧目录；中途断网、源全挂时旧版本原样保留
- **重装保留配置**：替换前自动存下 `config/`、`config.yml`、`appsettings.json`、`.env`，换完再放回去，省得重新配一遍
- **清单防呆**：清单里目录名带 `/`、`..` 或为空时整条跳过并提示，绝不会让 `rm -rf` 打到 `$HOME`
- **日志不会无限长**：`install.log` 超过 5000 行自动缩到最近 2000 行
- **手机专项适配**：Termux / ZeroTermux 的端口反查、后台常驻、非交互装包、开机自启全套走独立分支，详见下节

---

## Termux / ZeroTermux 专项适配

Termux 和 ZeroTermux 是同一套环境（`$PREFIX` 含 `com.termux` 即自动识别为 `Android / Termux`，ZeroTermux 同样命中）。手机上和服务器不一样的坑，脚本单独做了处理：

| 场景 | 手机上的问题 | 脚本的做法 |
|---|---|---|
| 端口反查 | Termux 默认不带 `ss`（iproute2）和 `lsof`，端口被谁占着查不到 | 新增 `/proc/net/tcp` / `tcp6` 反查：按 LISTEN 状态的 inode 找 `/proc/*/fd` 对应 PID；装了 `ss` 也照样兼容。`stop`、`status`、健康检查都受益 |
| 后台启动 | 部分环境没有 `setsid`，后台进程跟着终端一起退 | `svc_launch`：有 `setsid` 用 `setsid`，没有就退回 `nohup … &`，两条路都验证过 |
| 后台启动提示 | 服务器提示「已后台运行」就完了，手机上不知道还要保活 | 菜单 2 后台启动成功后，额外打印 4 条手机保活：通知栏点 `Acquire wakelock`、电池优化设为「不受限制」、别从最近任务划掉 Termux、要开机自启去菜单 8；PID 取不到时按 2536 端口反查兜底 |
| 开机自启 | Android 没有 systemd，菜单 8「装成系统服务」形同虚设 | Termux 下菜单 8 自动变为「开机自启（Termux:Boot / 手机后台）」，确认后写入 `~/.termux/boot/bot-<目录名小写>.sh`（申请唤醒锁 → 等 8 秒 → 后台拉起 Bot，日志仍进 `~/.bots/<目录>.out`），并提示装 Termux:Boot、国产系统自启动放行、Android 12+ 关掉「子进程限制」 |
| 装包交互弹窗 | `pkg update` 遇到 conffile 冲突会弹 Y/I/N/O/D/Z 交互框，在手机小键盘上直接卡死 | 所有 `pkg update` 改用 `DEBIAN_FRONTEND=noninteractive pkg update -y -o Dpkg::Options::="--force-confold"` |
| 切后台断下载 | 装依赖/拉代码时锁屏或切应用，系统掐掉进程 | 前置检查阶段自动执行 `termux-wake-lock` 拿唤醒锁；缺 `termux-tools` 时明确警告并给出 `pkg install -y termux-tools` |
| 环境自检 `c` / `--check` | 手机上到底缺什么（存储权限、唤醒锁、ss）看不出来 | 新增 Termux 专项段：Android 版本、PREFIX 是否可写、唤醒锁可用性、`~/storage` 是否授权、`ss` 有无、端口反查走的哪条路，外加后台常驻入口与 4 条保活建议 |
| 体检 `hzab doctor` | 同上 | 多一行 `Termux  Android <版本> · 唤醒锁 可用/缺 · 存储 已授权/未授权 · ss 有/无` |
| 使用教程 | 教程按服务器写「systemd」，手机照着做不了 | `使用教程.txt` 的「本机信息」里服务化改为「菜单 2 后台启动 + 菜单 8 Termux:Boot」，并附两行手机保活说明 |

> 在 ZeroTermux 里再套 proot 容器（Ubuntu / Arch 等）运行时，容器内按普通 Linux 流程走（apt/pacman、tmux 常驻），不套用 Termux 分支。

---

## 目录约定

```
~/.bots/
├── installer.sh        脚本本体（hzab / botm 指向它，删了下载目录也能用）
├── bots.conf           清单缓存
├── install.log         安装日志（每一步都在这里）
├── current.conf        最近安装的 Bot
└── 协议端-xxx-教程.txt  各协议端接入说明

$PREFIX/bin/hzab        Termux 下的入口命令
~/.termux/boot/         Termux:Boot 开机自启脚本（菜单 8 生成）
~/.local/bin/hzab       普通用户下的入口命令（自动写 PATH）
~/TRSS-Yunzai/ …        各 Bot 目录
```

---

## 清单机制

`bots.conf` 每行一个 Bot：

```
id|名称|类型|目录|仓库地址(多个用 ; 分隔，按顺序回退)|二进制直链|说明|Python 上限(可选)
```

- 类型：`node` / `py` / `go` / `gobuild` / `plugin` / `bin`
- 第 8 段 `pymax` 可选（如 `3.11`）：装依赖锁死老版本的项目时，脚本会优先挑不超过该版本的 `python3.X` 建 venv
- 二进制项支持按平台挑：`[linux-arm64]地址;[win-amd64]地址;…`
- 五源拉取：raw → gh-proxy → jsDelivr(cdn / gcore / fastly)，全失败退本地缓存，再退脚本内置默认
- 想自己维护清单：`BOTM_MANIFEST=/path/to/bots.conf hzab`
- 每条记录都会校验：编号必须是数字、类型必须是六种之一、目录必须是单层普通名字；不合格的行跳过并提示，不会中断整份清单
- 只要还剩一条合法记录就继续用你的清单；一条都不合法（比如代理返回了 HTML 错误页）才回退内置默认
- 新增 Bot 加一行即可；下架就在行首加 `#` 注释，不用删

---

## 环境变量

| 变量 | 作用 |
|---|---|
| `DRYRUN=1` | 只打印将执行的命令，不真装（跨平台自检用） |
| `BOTM_THEME=light` | 强制浅底配色（默认按 `COLORFGBG` 自动判断） |
| `BOTM_COLOR=1` | 强制上色（输出被重定向时也能看到颜色） |
| `NO_COLOR=1` / `BOTM_NOCOLOR=1` | 关闭全部颜色，纯文本输出 |
| `BOTM_MANIFEST=` | 指定本地清单文件 |
| `BOTM_BASE=` | 安装数据目录（默认 `~/.bots`）；多开并存时给每个实例不同目录 |
| `BOTM_CMD_NAME=` | 落地命令名（默认 `hzab`）；多开时避免命令冲突 |
| `BOTM_CMD_PATH=` | 命令落地目录（默认按平台自动判定） |
| `BOTM_CMD_ALIASES=` | 额外命令别名（空格分隔，默认 `<主命令> botm`） |
| `BOTM_EXTRA_URLS=` | 追加自建镜像地址（逗号分隔，`__P__` 占位符替换为仓库内相对路径） |
| `BOTM_SETTINGS=` | 覆盖持久化设置文件路径（默认 `$BOTM_BASE/settings.conf`） |
| `BOTM_NO_WATCHDOG=1` | 临时禁用本次 `run.sh` 的崩溃自动重启（不影响 settings.conf 里的开关） |
| `BOTM_MIN_SIZE=` | 下载产物最小体积（字节，默认 1024）；小于该值或返回 HTML 错误页直接判失败 |
| `BOTM_SERVICE=` | 强制服务类型，如 `BOTM_SERVICE=systemd` |
| `UNITDIR=` | 覆盖 systemd 单元目录（默认 `/etc/systemd/system`） |
| `BOTM_QQ=` / `BOTM_PROTOPASS=` | 非交互传协议端账号密码 |
| `BOTM_UNAME` / `BOTM_ARCH` / `BOTM_OSR` / `BOTM_WSL` | 伪造平台，仅用于自动化测试 |

---

## 常见问题

**Q：装完敲 `hzab` 提示 command not found？**
命令目录（`~/.local/bin` 或 `$PREFIX/bin`）不在 PATH。脚本会自动往 `~/.bashrc` 追加一行并注释 `# hzab`；重开终端或 `source ~/.bashrc` 即可。临时也能用 `bash ~/.bots/installer.sh`。

**Q：卡住 / 很慢？**
首次要联网装 node、redis、拉依赖，慢是正常的。屏幕有实时输出，日志在 `~/.bots/install.log`。

**Q：Yunzai 启动报 Redis 连接错误？**
没装或没起 redis。脚本安装时会处理；手动补：Termux `pkg install redis`、Debian `sudo apt install redis-server`，再 `redis-server --daemonize yes`。

**Q：协议端一直重连？**
先确认 Bot 已经起来并在监听 2536，再确认协议端配置里是 `ws://127.0.0.1:2536/OneBotv11`，不是 6700。

**Q：手机上切后台 / 锁屏就断，或者退出 Termux 后 Bot 没了？**
先看菜单 2 后台启动后打印的 4 条保活：通知栏点 `Acquire wakelock`、系统电池优化把 Termux 设为「不受限制」、不要从最近任务里划掉 Termux（退出用返回键）、Android 12+ 在开发者选项里关掉「子进程限制」。想开机自动拉起，装 Termux:Boot 后在 Bot 启停菜单按 `8`。

**Q：Termux 里跑 Lagrange 报 not found？**
缺 glibc，正常。换 go-cqhttp，或进 proot 容器再跑。

**Q：想重装 / 换版本？**
启停菜单 `9` 重新安装（重新 clone + 重装依赖），或直接 `hzab --install <编号>`。重装会重建目录，但 `config/`、`appsettings.json`、`.env` 这些会自动保留；拉不到代码时旧目录不动。

**Q：怎么彻底删掉某个 Bot？**
`hzab --uninstall 8`（编号或名称都行），或启停菜单里按 `d`。只删它自己的目录，不动 `~/.bots` 里的日志和其他 Bot。

**Q：Bot 半夜崩了怎么办？**
默认已开崩溃自动重启：`run.sh` 会按退避间隔自动拉起进程，日志（`~/.bots/<目录>.out`）里会看到 `[守护] 进程退出（退出码 …）`。想关掉：`hzab --config auto_restart 0`；想临时停掉且不触发重启：正常用 `hzab stop <编号>` 或前台 Ctrl+C。

**Q：升级 / 重装前想留个后路？**
`hzab --backup <编号|名称>`（或启停菜单 `b`）打包到 `~/.bots/backups/`；出问题用 `hzab --restore <编号|名称|备份文件名>` 回滚，菜单 `m` → `7` 也能选份恢复。备份不包含可重装的依赖目录，体积很小。

**Q：脚本哪天会不会失效？**
本体在 `~/.bots/installer.sh`，离线可用；Bot 地址在 `bots.conf`，作者换地址只改清单，脚本不用重发。仓库和清单都在你自己的 GitHub 账号下。

---

## 仓库构成

| 文件 | 作用 |
|---|---|
| `install.sh` | 引导脚本：多源取 `version` 选最新版 → 按 md5 校验主脚本 → 执行（不用 `curl \| bash`，避免吃 stdin） |
| `i` | `install.sh` 的同内容短路径别名，供一键命令使用（`…@main/i`） |
| `bot-install.sh` | 主脚本，全部逻辑（约 4700 行纯 bash，`shellcheck -S warning` 零告警） |
| `bots.conf` | Bot 清单，运行时实时拉取 |
| `version` | 版本单一真源：`version=` 与 `md5=`，自更新和入口脚本都拿它比对 |
| `bot-install-termux.sh` | 兼容转发壳，老链接仍可用 |
| `.github/workflows/validate.yml` | push 时校验脚本语法、shellcheck 与清单格式 |
| `.gitignore` | 挡掉发布用的临时分片和系统垃圾，避免误提交 |

安装后生成的 `hzab` 不在仓库里，是脚本落地时写入命令目录的转发壳。

---

## 已知边界

- Windows 只用 MSYS2(MINGW64) 验证过代码路径，后台启动依靠 VBS 新窗口；系统服务仅 Linux 有（Windows 更适合计划任务）
- macOS 未做 launchd 守护，长期运行建议 `tmux`
- Zhenxun 需要 PostgreSQL + playwright，手机能装但很重，脚本只负责装好并提示建库
- NapCat / ComWeChat 在手机端确实不可行，菜单给的是替代路线，不做假安装
- Docker 是「容器内可直接运行」，本仓库不提供预构建镜像

---

## 版本记录

- **v8.5.0** 对标 TRSS 脚本补齐运维能力：
  - **持久化设置与可选镜像源**：新增 `~/.bots/settings.conf` 与 `hzab --config [键 值]`；`gh_mirror` 支持 `auto` / `direct` / `ghproxy` / `mihomo` / `jsdelivr` / `gcore` / `fastly` 或自定义模板（`__P__` 占位），选中的源排在 `repo_urls()` 首位；`npm_registry`、`pip_index` 覆盖 pnpm / pip 安装与更新时的包源；`auto_restart`、`keep_backups` 控制看门狗与备份份数。
  - **镜像池实测更新**：新增实测可用的 `ghproxy.mihomo.me`，移除已失效的 ghproxy.net / ghfast.top / github.moeyy.xyz / gh.wuliya.xin / abskoop；`dl()` 按「直连 → gh-proxy → mihomo → jsDelivr」依次回退，克隆镜像也跟随所选前缀（带 `__P__` 的文件模板不会误用于 clone）。
  - **崩溃自动重启看门狗**：生成的 `run.sh` 内置守护循环，异常退出按 3s 起步翻倍至 60s 退避重启，稳定运行 ≥30s 后重新计；信号捕获 + `.stop` 标记保证 `hzab stop` / Ctrl+C 正常停止不复活；`auto_restart=0` 或 `BOTM_NO_WATCHDOG=1` 退回原「直接执行」行为。
  - **一键备份 / 恢复**：`--backup [all|编号|名称]`、`--backups`、`--restore <文件|编号|名称>` 与菜单 `m` 设置中心的备份 / 恢复入口；备份自动排除依赖目录与日志，按 `keep_backups` 裁剪旧份；恢复前校验归档不含绝对路径 / `..` / 多顶层目录，先停进程、原子替换、失败回滚，并在原先运行时自动重新拉起。
  - **菜单整合**：主菜单新增 `m 设置与备份`（镜像源、自动重启开关、npm/PyPI 源、备份保留数、立即备份、列表恢复），Bot 启停菜单新增 `b` 备份此 Bot；`--help` 补齐新子命令。

- **v8.4.0** Termux / ZeroTermux 专项适配：
  - **免 ss / lsof 的端口反查**：读 `/proc/net/tcp`、`/proc/net/tcp6` 找 LISTEN inode，再按 `/proc/*/fd` 反查 PID；`pid_by_port` 在 `ss`、`lsof` 都拿不到结果时自动退回它，Termux 默认没装 iproute2 也能停 Bot、看占用。
  - **无 setsid 也能后台常驻**：新增 `svc_launch`，有 `setsid` 走新会话，没有就退回 `nohup … &`。
  - **后台启动加手机保活提示**：新增 `menu_bg_start`，菜单 2 启动成功后打印 4 条保活与开机自启入口；PID 取不到时按 2536 端口反查兜底。
  - **开机自启（Termux:Boot）**：新增 `termux_boot_service`，Termux 下菜单 8 由「装成 systemd 服务」变为「开机自启（Termux:Boot / 手机后台）」，生成 `~/.termux/boot/bot-<目录>.sh`（唤醒锁 → 等待 → 后台拉起，日志进 `~/.bots/<目录>.out`），附 Termux:Boot、国产系统自启、Android 12+ 子进程限制说明。
  - **pkg 非交互**：`pkg_update`、`termux_repo_fast`、`termux_repo_fix` 里的更新统一加 `DEBIAN_FRONTEND=noninteractive` 与 `-o Dpkg::Options::="--force-confold"`，不再卡 dpkg 的 conffile 交互框。
  - **前置检查拿唤醒锁**：`preflight` 在 Termux 下自动 `termux-wake-lock`，缺 `termux-tools` 时给出明确警告。
  - **自检 / 体检 / 使用教程三处同步**：`--check` 新增 Termux 专项段（Android 版本、PREFIX、唤醒锁、存储权限、ss、保活建议）；`doctor` 多一行 Termux 状态；`使用教程.txt` 服务化改为菜单 2 + 菜单 8 并附保活说明。
  - **一键命令改为单链**：README 顶部主推 `bash <(curl -fsSL https://cdn.jsdelivr.net/gh/huazhao698/bot-installer@main/install.sh)`，国内网络不用挂代理、不用换链接；raw 直连与五镜像入口收进折叠备用区。
  - **一键命令再精简**：新增仓库根文件 `i`（与 `install.sh` 同内容的短路径别名），README 主命令缩为 `bash <(curl -fsSL https://cdn.jsdelivr.net/gh/huazhao698/bot-installer@main/i)`。

- **v8.3.2** Termux 上镜像入口写盘失败的修正：
  - README 的「五镜像入口」原先落盘到 `/tmp/hzab.sh`，而 Termux / ZeroTermux 的根目录没有可写的 `/tmp`，于是每个源都 `curl: (23) Failure writing output to destination`，最后 `bash: /tmp/hzab.sh: No such file or directory`。
  - 现在落盘目录改为 `${TMPDIR:-$HOME}/hzab.sh`（Termux 的 `TMPDIR` 是它自己的 `$PREFIX/tmp`，其他系统退回 `$HOME`），并补充说明；脚本本体不依赖 `/tmp`，无需改动。

- **v8.3.1** 协议端（go-cqhttp / Lagrange）启停与判活纠正：
  - **协议端不再拿 2536 当判活条件**：go-cqhttp / Lagrange 是反向去连 Bot 的 2536，自己并不监听它。之前 `start` 会等满 20 秒判失败、`health` 报「端口未监听」；现在协议端按「进程活着且连续稳定 3 秒」判就绪，刚起秒退立刻判失败并打印最后 12 行输出。
  - **修复 `stop` 误杀别的 Bot**：以前 `stop` 一个没在跑的 Bot 时，会按 2536 端口反查 PID，把正在听 2536 的另一个 Bot 当成本 Bot 停掉并报成功；现在端口反查必须确认该 PID 的工作目录就是本 Bot 目录才采信。
  - **状态页不再张冠李戴**：已停止的 Bot 不会再把别人占用的 2536 显示成自己的端口 / 运行中；协议端的 PORTS 列只算它自己真实监听的端口。
  - **防陈旧 pid 文件误杀**：`.run.pid` 里的 PID 能看 `/proc` 时会核对工作目录 / 命令行是否仍在 Bot 目录里跑，PID 被系统复用或目录被复制过时不再认错进程（无 `/proc` 的平台仍以 pid 文件为准）。
  - **go-cqhttp 空密码提示**：实测 v1.2.0 密码留空会报「当前协议不支持二维码登录」直接退出，配置与教程中提前给出补救办法（填 `account.password` 或改用 Lagrange.OneBot）。
  - **链路自检更准确**：列出所有已装 Bot，分别检查 Yunzai 系反向 2536 与 ZeroBot 系正向 6700，不再把只装了 ZeroBot 的情况显示成「未装 Bot」。

- **v8.3.0** 执行策略与实时异常处理加固：
  - **下载产物先校验再落地**：拒绝 HTML 错误页 / 过小文件 / 压缩包 magic 头不符的产物；换源时重建临时文件，避免上一源的半截被续传拼进真实包，失败不留半截文件。最小体积可用 `BOTM_MIN_SIZE` 调。
  - **步骤超时强制收口**：单步超时先 TERM 整棵树，2 秒不退再 KILL 子孙与主进程，杜绝挂起子进程留下僵尸占端口 / 网络。
  - **启动前轻量探测下载源**：工具就绪后先探一次清单源，全部不通提前给出明确排查提示（不阻断，仍可用本地缓存 / 内置清单继续），不再等到拉代码阶段才报错。
  - **单实例锁防 PID 复用误判**：锁文件记 PID + 启动时间，复用时核对进程命令行确属本脚本；被系统回收的 PID 不会再把别的进程误判成占用。
  - **PATH 写入补 `.profile`**：登录 shell / 交互式 shell 的启动文件都补一行，避免新开终端找不到命令。

- **v8.2.0** 对标 TRSS 官方脚本补齐可配置性与多源冗余：
  - **下载源从 4 个扩到 5 个**：raw → gh-proxy → jsDelivr(cdn / gcore / fastly)，新增 fastly 官方节点；清单、自更新、引导入口三处共用同一套源生成逻辑，不再各写一份漂移。
  - **安装目录 / 命令名 / 命令目录 / 别名均可环境变量覆盖**（`BOTM_BASE` / `BOTM_CMD_NAME` / `BOTM_CMD_PATH` / `BOTM_CMD_ALIASES`），多个实例并存时命令、目录互不冲突；自建镜像用 `BOTM_EXTRA_URLS` 追加。
  - **Windows / MSYS2 / WSL 自动生成桌面快捷方式**（找不到 PowerShell 或非 Windows 环境静默跳过，不阻断安装）；命令名做白名单校验，防环境变量注入命令行。
  - 保留既有优势：纯可读 bash 可审计、七类包管理器识别、单实例锁、端口归属复核、断点续装；未引入 TRSS 强绑 Arch、闭源混淆、tmux 依赖等做法。

- **v8.1.6** 入口脚本不再被 CDN 缓存牵着走：
  - 之前 `install.sh` 取 `version` 是"第一个源取到就停"，而几个镜像的 `@main` 刷新时间不同（实测同一时刻 jsDelivr 给 8.1.3、gcore 给 8.1.4、raw 给 8.1.5），于是刚发版就跑一键命令的人可能装到旧版。
  - 现在把**所有源**的 `version` 都看一遍，用 `sort -V` 取语义版本最高的那组当目标，再按它的 md5 逐源校验主脚本。
  - 新增兜底：如果所有镜像都还没刷新到目标版本，会挑"能拿到的最新一版"继续装，并明确提示"先给你装 vX，装完 `hzab --self-update` 或过几分钟重跑可升级"——不再直接失败。
  - **实测四个场景**（本地镜像桩模拟真实 CDN）：旧源在前 + 新源在后 → 跳过旧源装到最新；只有旧版脚本 → 给提示并装旧版；全部源不可达 → 报错退出并给出下载地址；连 `version` 都取不到 → 退回"体积+语法"校验照常安装。

- **v8.1.5** 让"装了旧版"这件事能被看见：
  - 入口脚本每次运行都会把远端 `version` 落到 `~/.bots/version.remote`，但主脚本从来没读过它。于是 CDN 缓存还没刷新时，从 jsDelivr 装到的是上一版，用户却看不到任何提示。
  - 现在主菜单启动时会读这个本地文件（**不联网、不加延迟**），只有远端版本确实更新时才提示"远端已有 vX，运行 `hzab --self-update` 可更新"；远端反而更旧（CDN 回退缓存）或同版本时不吭声，避免误报。
  - 版本比较用 `sort -V` 做语义比较，`8.1.10 > 8.1.5` 不会被判错；`version.remote` 缺失或内容异常时静默跳过。
  - **实测六种输入**：远端更新 → 提示；远端更旧 / 同版本 / 空版本 / 文件不存在 → 全部无输出；`8.1.10` vs `8.1.5` → 正确提示。

- **v8.1.4** 修一个"每次装都会碰到、但一直被忽略"的隐性缺陷：
  - **同一代码源的重试之前其实没生效**：`clone_repo` 里为了用 `;` 分隔多源把 `IFS` 改成了 `;`，导致 `$(seq 1 2)` 输出的两行被拼成一个值 `1<换行>2`，重试循环只跑一次，还会往终端甩一句 `[: 1 2: integer expression expected`。网络抖一下就换源、不再自动重试同一源，正是"手机上一次过不去"的隐形原因之一。
  - 现在改用算术循环，重试次数照 `BOTM_CLONE_TRIES`（默认 2）走；填了非数字自动回落到 2，不会因为手误把重试关死。
  - **实测三种情况**：同一源连着失败 → 第 2/3 次分别打"同一源第 N 次重试"，耗尽后换下一个源；同一源第 3 次才通 → 正常落地并继续；所有源都失败 → 明确报"所有代码源均失败，请检查网络（原有安装未被删除）"，非 0 退出。全新 HOME 真装 TRSS-Yunzai 全程无该报错，装完 start/status/stop 正常。

- **v8.1.3** 做一轮"输出不带你机器信息 + 仓库归位"：
  - **体检/报错里的本机路径收起来**：`hzab doctor` 的环境行只报有没有 `PREFIX`、家目录一律显示 `~`；`die`、看门狗、日志查看里的路径同样显示成 `~/.bots/...`。这样把整段体检或报错贴出去时，不会顺带暴露目录结构和用户名。
  - **清理仓库遗留物**：删掉早前发布流程误留的临时分片目录，新增 `.gitignore`（`_rel*/`、`*.b64`、系统垃圾）挡在未来，仓库里只剩真正要发布的文件。
  - **文档与实测对齐**：`仓库构成` 表补上 `version` 与 `.gitignore`，行数按当前实测更新。

- **v8.1.2** 专治"真实环境下会踩到的那几种情况"：
  - **单实例锁**：`~/.bots/.lock` 记进程号。Termux 里手抖连点两下、或两个窗口同时装，第二个会直接说"已经有一个 hzab 在跑（PID xxx）"，不再两个进程把同一目录的依赖写坏；退出（含 Ctrl+C、报错）自动放锁，卡死留下的旧锁因为 PID 已消失会自动被接管。
  - **"起来了"必须真是自己起来了**：`await_up` 判定就绪时复核 2536 的归属——如果端口被别的程序占着，即使本进程还活着也不再报"✔ 已就绪"，而是持续提示"端口被 PID xxx 占着，我们的进程还没接管"，最后明确判失败。
  - **进程活着 ≠ 能用**：`hzab start` 遇到"进程在但端口一直不通"（卡死/崩在加载阶段）不再回一句"已在运行"糊过去，而是等 10 秒复核，再给"多半卡住或已崩，试 `hzab restart`"的结论。
  - **退出码可信**：`hzab start/stop/restart`、`--install`、`--start` 失败一律返回非 0，且不再打印"完成"；写脚本批量部署时能直接判断成败。
  - **`hzab log` 不挂住**：非终端环境（被管道、脚本调用）只打印末尾 80 行就退出，不再 `tail -f` 卡死。
  - **自我更新原子替换**：`--self-update` 和自身备份改成"写同目录临时文件再 `mv`"，不会在覆盖正在执行的本脚本时被 bash 读到半截内容；同版本号但文件不一致时提示"本地文件和远端不一致，已按远端重写"。
  - **实测记录**：真实 SIGINT 中断在 deps 阶段 → 打"已中断…重跑会从断点继续"、无孤儿进程 → 重跑自动跳过拉取并装完；外部程序占 2536 时 start 返回 1 并说明原因；kill -9 掉 Bot 后 `status` 正确显示"已停止"；`restart` 正常重启并 HTTP 200。

- **v8.1.1** 把"出问题查得到、装完管得住"做到底，并用真机级安装跑了一遍：
  - **`hzab doctor` 环境自检**：一次看全系统/内核/架构、内存与磁盘余量、curl/git/node/pnpm/python/go/redis 是否就位、2536 端口归谁（PID + 命令行 + 目录归属）、已装 Bot 运行状态、四个下载源各自实测速度、远程清单条数与日志末行，最后给一句结论（可直接装 / 先处理哪条）。用户只需把整段贴给作者即可定位。
  - **`hzab update <编号|名称>` 增量更新**：`fetch --depth 1` → `reset --hard FETCH_HEAD` → 重装依赖；装依赖失败自动回滚到上一个 commit（并恢复可用依赖），原来在跑就自动重启。菜单「3 更新代码与依赖」走同一套逻辑，不再是裸 `git pull`。
  - **端口占用说清楚是谁**：启动前若 2536 被占，直接给出 PID、命令行、以及"是不是本脚本装的 Bot"（按 `/proc/<pid>/cwd` 归属判断）。修掉两个误判：以前会把**别的程序**占着端口当成"本 Bot 已在运行"而假成功；`await_up` 也会把别人的端口当成自己就绪。
  - **装之前先看空间**：剩余 < 300 MB 直接拒装并给出清理命令（`pkg clean`、`rm -rf ~/.cache/pnpm ~/.npm`），< 1.5 GB 提醒，避免装到 90% 写满卡死。
  - **步骤超时分级**：拉代码/下载默认 900 秒、装依赖默认 1800 秒就判超时（手机弱网不至于被误杀，又不会无限挂），`BOTM_NET_TIMEOUT` / `BOTM_DEPS_TIMEOUT` 可改；`BOTM_STEP_TIMEOUT` 仍可一键统一覆盖。
  - **dpkg 全程静默**：入口即 `DEBIAN_FRONTEND=noninteractive`，ZeroTermux 改过 `bash.bashrc`/`profile` 也不会把 Y/N 询问丢进 shell。
  - **实测记录**：全新 HOME 真装 TRSS-Yunzai（169 MB 代码 + pnpm 依赖）→ 后台启动 → `/status` 返回 200；`update` 成功更新、坏依赖时回滚到旧 commit、运行中自动重启；外部程序占 2536 时明确报"本 Bot 起不来"；`doctor` 在真实运行环境核对通过。

- **v8.1.0** 照着 TRSS 的脚本取长补短，把「装完之后管得住」补齐：
  - **借鉴 TRSS 的四件事**：单一真源（`version` 里的版本号 + md5）、多源轮换（一个地址失败立刻换下一个）、启动前自愈（缺代码自动 clone、缺依赖自动装）、命令直通（`hzab start/stop/...` 一句话干完，不必进菜单）。同时没照搬它的毛病——出错不 `exit 1` 甩手、不串行 `sleep 5` 等换源、不强改系统 locale、核心逻辑不编译成黑盒。
  - **子命令直通**：`hzab start 1`、`hzab stop 1`、`hzab restart 1`、`hzab log 1`、`hzab health 1`、`hzab status`、`hzab ps`；不带参数照样进菜单。`hzab --install 1 --start` 装完直接后台起，一步到位。
  - **健康检查不再只看端口**：`hzab health 1` 会请求 OneBot 的 `/status`，分三种结论——端口没听 / 端口在听但接口没响应 / 接口正常（HTTP 200），退出码 0/1/2/3 可被脚本判断。
  - **启动一定认得出进程**：`run.sh` 启动时写 `.run.pid`，`status` / `stop` 依次用「pid 文件 → 命令行匹配 → 端口反查 PID」三层兜底，`exec` 换掉进程名也能精确找到、干净停掉。
  - **日志轮转**：每次启动把上一轮 `.out` 存成 `.out.1`，状态页 LAST LINE 不会再显示上一次的旧报错。
  - **clone 更抗抖**：每个代码源自动重试 2 次（`BOTM_CLONE_TRIES`），全部直连失败后把 GitHub 地址套上加速前缀（gh-proxy）再拉一轮，手机端「拉一半断掉」的概率明显下降。
  - **`--self-update` 真校验**：先取 `version` 里的版本号与 md5，版本和 md5 都一样直接说「已是最新」；下载后比对 md5、过一遍 `bash -n`，不符自动换下一个源。
  - **入口脚本同步升级**：`install.sh` 先读 `version` 再比对 md5，不符就换源重下；取不到 `version` 时退回「体积 + 语法」基础校验，老线路也不至于卡死。

- **v8.0.0** 重点解决「装的时候看不见、断了得重来」——全程能看到实时状态：
  - **不再黑屏像卡死**：每一步改成心跳式，有输出立刻透传；超过 8 秒没新输出就报 `… 已用 12s`，45 秒还静默会标黄提示「已等 Ns 无新输出（Ctrl+C 可中止）」，结束打 `✔ 23s` 或 `✘ 41s（退出码 1）`。
  - **Ctrl+C 干净收场**：按一次就把子孙进程全带走（递归 `pgrep -P`，管道里的 `tee`、`git`、`pnpm` 都不留孤儿），删掉 `.clone.*` / `.keep.*` 半截目录，提示「已完成的步骤记住了，重跑会从断点继续」并给日志路径，退出码 130。
  - **切后台不断线**：`trap '' HUP`，Termux 切到后台、锁屏时不打断安装；有 `termux-wake-lock` 时进菜单前自动申请，避免被系统休眠掐掉。
  - **断点续装**：`~/.bots/state/` 记 `clone` / `deps` / `start` 三个阶段，重跑时已完成的直接跳过（`✔ 代码已就绪，接着上次继续`）；启动时扫 `*.run` 提示「上次 TRSS-Yunzai 停在 deps 这步」；想彻底重来用 `--fresh` 或菜单「9 重新安装」。
  - **地址并发测速**：清单、镜像、入口不再串行试，一次并发测完按实测速度排序，死链排最后，4 个地址约 1 秒出结果（原来最坏 4×6 秒）。
  - **实时状态面板**：`hzab --status`（或菜单 `s`）给出 NAME / STATE / PID / PORTS / UPTIME / MEM / LAST LINE，端口只算这个 Bot 自己的进程在听的（按 PID 归属查 `ss`），`--status watch` 每 2 秒原地刷新、任意键返回。
  - **实时日志**：`hzab --logs [名称]` → `tail -n 40 -f`，不带参数看安装日志。
  - **启动看门狗**：后台启动后原地刷新「进程已起（PID 12345），等端口 2536 就绪 3s/12s」，就绪打 `✔ 已就绪`，超时给日志最后 12 行，不再「启动成功」其实没起来。
  - **单步超时保护**：`BOTM_STEP_TIMEOUT=180` 可给每步设上限，超时递归杀掉并返回 124。

- **v7.9.0** 入口不再依赖 `raw.githubusercontent.com`（部分线路直接被 RST，报 `curl: (35) Connection reset`）：
  - 安装入口、清单 `bots.conf`、自更新、二进制下载全部改成多源轮询：`raw → gh-proxy.com → cdn.jsdelivr.net → gcore.jsdelivr.net`，任一通就行。
  - 每次尝试限 6 秒连接 + 低于 2 KB/s 撑不过 10 秒即换下一个，不再在死镜像上耗半分钟。
  - raw 地址还会自动改写成语义等价的 jsDelivr 形式（`.../gh/用户/仓库@分支/路径`）再试一遍。
  - 清掉实测已失效的镜像（ghproxy.net、ghfast.top、hub/raw.gitmirror.com、ghp.ci），少走弯路。
  - 手机端推荐入口：`bash <(curl -fsSL https://gh-proxy.com/https://raw.githubusercontent.com/huazhao698/bot-installer/main/install.sh)`，走不通再换 `https://cdn.jsdelivr.net/gh/huazhao698/bot-installer@main/install.sh`。

- **v7.8.0** 专治"下载慢、卡住、自己断"：
  - **开机先测速换源**：Termux 官方源在国内常年只有十几 KB/s（实测 11 KB/s，镜像 57 KB/s），脚本启动先给清华/中科大/北外/官方各测一次速度，当前源慢到 70% 以下就直接换，原 `sources.list` 备份、`pkg update` 校验不过自动还原。不想让它动源就 `BOTM_NOMIRROR=1`。
  - **慢到没救就判失败**：`curl` 加 `--speed-limit 3072 --speed-time 12`，低于 3 KB/s 撑不过 12 秒直接放弃换下一个源，不再一挂十几分钟；下载带 `--progress-bar`，能看见在动。
  - **断了能续**：`curl -C -`，大文件（Node 包、pip 包）断流后从断点接着下，不再从 0 开始。
  - **git 不再假死**：`GIT_HTTP_LOW_SPEED_LIMIT=3072`、`GIT_HTTP_LOW_SPEED_TIME=15`，加 `-c http.version=HTTP/1.1`，拉代码卡住会主动断开走下一个地址，而不是等到 `RPC failed`。
  - **国内优先镜像**：Termux / `BOTM_CN=1` 下 `pnpm i` 先走 `registry.npmmirror.com`、`pip` 先走清华源，失败再退回官方源（原来要等官方源失败才换，等于先白等一轮）。

- **v7.7.1** 开机先做环境体检，缺什么当场装好再进菜单（跟 TRSS 脚本一个思路）：
  - **启动即预检**：进来先查 `curl`、`git`，缺的直接用包管理器装上，装好复核一遍再进主菜单，不再等你选完 Bot 才在某一步报「找不到 git」。
  - **装不上自动修源**：第一次装失败 → 更新索引重试；`pkg update` 也不通时，Termux 下自动切**清华/中科大/北外**三个国内镜像依次试，原 `sources.list` 备份成 `sources.list.bak.hzab`，都不通才提示你跑 `termux-change-repo`。
  - **按需才装重家伙**：Node / pnpm / redis / go 仍然只在真正要装的那个 Bot 类型里才拉，避免没用的机器被塞一堆东西。
  - **换源只动主源**：只重写 `termux-main` 那一行，`root-repo` / `x11-repo` 等你额外加过的源原样保留；三个镜像都不通会自动还原原文件。
  - **流水线日志带时间戳**，修掉了 `08` 这类小时数被 printf 当八进制解析的告警。
  - 预检过程写进 `~/.bots/install.log`，出错能回查到底卡在哪个包。

- **v7.6.2** 底部快捷键那行右框线对齐（`↑↓` 只占 1 列，量宽度时两处箭头都换成 ASCII，之前只换了一个，整行少 1 格，右边框会往回缩一格）。

- **v7.6.1** 键盘界面改成真正的「原地刷新」，并修掉两处会让人以为卡死的地方：
  - **每个按键不再重画整屏**：首次画框，之后只把旧的选中行、新的选中行各覆盖一次（绝对光标定位），按一下亮一下，和 `tsab` 手感一致。
  - **干掉每帧几十个 fork**：宽度计算从 `wc -L` / `tput` / `$(seq)` 换成纯 bash 算术，`─` 横线与空格用 `printf` 预生成；Android 上每帧省掉的进程创建就是肉眼可见的延迟。
  - **Termux 装依赖不再弹 dpkg 对话框**：`pkg`/`apt` 走 `-o Dpkg::Options::=--force-confold`，`bash.bashrc`、`profile` 被 ZeroTermux 改过也不会中途停下来问你 Y/N；`pkg` 万一不认这个参数会自动退回原命令，不会把安装搞挂。
  - **`▸` 与 `↑↓` 的宽度**：这类 3 字节符号只占 1 列，量宽度时按 1 列算，选中行底色和右边框不会再错位。

- **v7.6.0** 选择 Bot 界面换成 TRSS 风格键盘对话框（`tsab` 那种）：
  - **带边框的对话框**：`╭─╮│╰╯` 画框，标题行居中 `Bot 安装管理器 v7.6.0`，副标题写系统与 `已装 N / M`，底部固定提示行，整屏原地重绘不再往下滚。
  - **键盘操作**：`↑↓`（或 `k`/`j`）移动，`Enter` 确认，数字 `1-10` 直跳，`p`/`l`/`u`/`c`/`0` 这些字母键直接进对应功能，`q` 退出；`Home`/`End` 跳首尾。
  - **整行反色高亮**：选中行背景色铺满整行（暗底深蓝、浅底亮蓝），类型色和 `● 已装` 标记保留，一眼能看出光标在哪。
  - **无依赖实现**：不依赖 `dialog`/`whiptail`，Termux 上不用额外装包；管道、日志、`BOTM_PLAIN=1` 自动退回编号输入，自动化不受影响。
  - **修掉清屏缺陷**：原来的 `clear 2>/dev/null >&2` 重定向顺序写反，把清屏序列一起吞了，导致真终端里界面层层叠加；现在只在 `stderr` 是终端时清屏，重定向到文件时日志保持干净。

- **v7.5.2** 选择 Bot 的界面重做（列对齐 + 类型徽标）：
  - **从「编号 + 名字」升级成表格**：`#` / `NAME` / `TYPE` / `STATUS` 四列对齐，表头下划线分隔，10 个 Bot 一眼能对比类型和装没装；顶部还有一行 `已装 2 / 10` 的总览。
  - **类型带颜色**：node 绿、py 黄、go 青、gobuild/bin 紫，扫一眼就知道哪个是云崽系、哪个是 Python 项目、哪个是预编译程序。
  - **状态列**：已装是反白 `● 已装` 小块，未装是灰色 `—`，不再是名字后面挂一长串 `[已安装]`。
  - **窄屏自适应**：终端宽度不足 60 列时，底部图例自动缩成「类型说明看 l（清单）」，不会折行把菜单撑乱。
  - 顺手修了 `0 退出` 会被当成 Bot 行、多渲染一个状态列的问题。

- **v7.5.1** 后台启动不再假报成功：
  - 选「后台启动」时如果 tmux 在但会话没建起来（socket 权限、tmux 装坏、非 TTY 环境），原来照样显示「已在 tmux 会话 bot 运行」，其实什么都没跑。现在建完会话会 `tmux has-session` 复核，没起来就自动退回 nohup 常驻，并把真实 PID 和输出文件路径报给你。

- **v7.5.0** 界面重做（配色亮度 + 安装流程 UI）：
  - **配色层重写**：改成 256 色取色，暗底终端用提亮后的青/绿/黄/紫（81/114/222/177）配亮白正文（231），不再用 16 色的暗青暗黄；浅底终端自动换成深色系（25/28/130/91 + 近黑正文 232），白底终端也能看清。`COLORFGBG` 自动判明暗，`BOTM_THEME=dark|light` 可强制。
  - **颜色可关**：`NO_COLOR=1`、`BOTM_NOCOLOR=1` 或输出被管道/重定向时，一条转义序列都不发（连 `\033[0m` 都不留），日志和 `--list` 重定向到文件是干净纯文本。
  - **顶栏 banner**：左侧竖条 + 亮白品牌名 + 紫色版本号 + 灰色环境行（系统 / 架构 / 包管理器），去掉会被中文撑歪的右边框。
  - **主菜单**：编号青色两位右对齐、名称亮白；已装的条目尾部显示反白 `● 已装` 小块；`p/l/u/c/0` 这类非数字项统一收进 `── 更多 ──` 分组，不再和 10 个 Bot 混在一起。
  - **安装流程**：步骤自动编号（`▶ 01 下载`），每步结束回报耗时（`✔ 2s` / `✘ 2s`），模拟模式明确标 `[模拟]`；完成页统一成「已安装 / 目录 / 协议端 / 接入方法 / 启动方式」的卡片，最后一句告诉你怎么再进来。
  - **清单页**：`--list` 从长段落改成 `ID / NAME / TYPE / DIR` 四列表格，中文说明下沉到每行下面，已装项带 `● 已装` 标记。
  - **自检页**：`c` 环境自检顶部显示当前真实界面模式（如「256 色 · dark 主题」或「纯文本（管道 / NO_COLOR）」），排查显示异常时一眼能看出脚本认到了什么。

- **v7.4.6** 自检误报（逐项执行暴露）：
  - **`p` → 链路自检里的「go-cqhttp 在运行」会误报**：原来用 `pgrep -f go-cqhttp`，任何命令行里带这个字符串的进程（连你自己的 `grep go-cqhttp`、看日志的终端）都会让它显示「在运行」。现在改成 `pgrep -x`（精确进程名），没有 `pgrep` 的机器直接按「未运行」处理，不再骗人。

- **v7.4.5** 协议端配置纠错（逐项执行暴露）：
  - **Yunzai 系与 ZeroBot 系同时装好时，`hzab` 里按 p 写出的 `go-cqhttp/config.yml` 只会留正向 6700**，反向 2536 被整段丢掉，结果 TRSS/Miao 收不到任何消息。现在 `servers` 用列表同时写 `ws-reverse`（2536）和 `ws`（6700），只装一边时仍按原来的单写法，三种情况都实测过。

- **v7.4.4** 提示纠错（逐项实测暴露）：
  - **依赖装不上时的手动提示说错命令**：原来直接打印包名（Termux 上只显示「手动执行：golang」），现在按系统给出完整命令（`pkg install -y golang` / `apt-get install -y golang` / `brew install go`）。
  - **pymax 兜底提示**：机器里一个满足上限的解释器都没有时（纯 Termux 只有 python3.12），装 Python 类 Bot 前就直说「继续装很可能失败，建议进 proot-distro 的 Ubuntu」，不再等 pip 编译半小时才炸。

- **v7.4.3** 真实安装链路复核补丁：
  - **pnpm 装好却提示失败**：npm 的全局 prefix 被改过（nvm、手动设置过 `npm config set prefix`、部分 Android 环境）时，`pnpm` 落到 `$(npm prefix -g)/bin` 而该目录不在 PATH，日志里明明 `added 2 packages`，脚本却判失败退出，整套 Yunzai 系直接装不下去。现在会自动把 npm 全局 bin 加进 PATH，并软链一份到命令目录。
  - **Node 版本提示**：Node 18/20 下装 Yunzai 系会刷 `engines >=22` 告警（@puppeteer/browsers 等 6 个包），不再静默，直接一行说清"告警正常、跑不起来先升级 Node"。
- **v7.4.2** Termux / ZeroTermux 专项修复（真机级仿真验证：装 Bot → `hzab` 进菜单 → 后台启动 → 收指令回文本全跑通）：
  - **入口命令换 Termux 原生 shebang**：Termux 没有 `/usr/bin/env`，生成的 `hzab` / `botm` / `run.sh` / `start.sh` 原来写 `#!/usr/bin/env bash`，没装 `termux-exec` 时会直接 `bad interpreter`。现在检测到 `$PREFIX` 就写 `#!$PREFIX/bin/bash`，裸 Termux 也能双击即跑。
  - **Python C 扩展前置提醒**：numpy / uvloop / shapely 在纯 Termux（Android libc）下常常编译失败，装 Python 类 Bot 前先提示走 `pkg install proot-distro && proot-distro install ubuntu`，避免卡在 pip 编译半小时。
- **v7.4.1** 深测修复（真机跑通了每个 Bot 的依赖安装）：
  - **pnpm 10+ 构建脚本**：新版 pnpm 默认跳过依赖构建脚本（esbuild / puppeteer 的 postinstall），不仅让 `pnpm i` 非 0 退出，还会让 Adachi-BOT 自己的 `pnpm start` 预检直接失败——装完根本起不来。识别到 `ERR_PNPM_IGNORED_BUILDS` 后改用允许构建重跑，镜像重试也带同样参数。
  - **Python 版本上限**：LittlePaimon 依赖锁死 numpy 1.24 / pillow 9.5 / shapely 1.x，在 Python 3.12 上连轮子都编不出来。清单新增可选第 8 段 `pymax`，脚本按上限挑 `python3.11` → `python3.10` 建 venv；挑中的解释器建不出 venv 时自动再降一档。
  - **venv 缺 ensurepip 兜底**：发行版只装 `python3` 不装 `python3-venv` 时，改走 `--without-pip` + get-pip，不再一句「创建失败」了事。
  - **pip 回退链**：锁文件装不上且仓库里有 `pyproject.toml` 时，改按区间依赖 `pip install .` 再试一次。
  - **Zhenxun 配置文件名纠错**：启动器只读 `.env.dev`（首次自动从 `.env.example` 生成），教程原来写 `cp .env.example .env` 会让 `DB_URL` 被 `.env.dev` 里的空值盖掉，必现 asyncpg 连接失败。
  - **LittlePaimon 配置纠错**：根 `.env` 只有 `ENVIRONMENT=prod`，真正生效的是 `.env.prod`，教程改为直接编辑 `.env.prod`。
  - **下载镜像扩容**：`ghproxy.net` 实测会断流，改为 `ghproxy.net` → `gh-proxy.com` → `ghfast.top` 依次重试。
- **v7.4.0** 可用性复核修复：修正 Zhenxun 启动入口（无 `__main__.py`，改为 `python -m zhenxun.cli`）；Python 解释器做 `python3` 兜底（Debian 系无 `python` 别名），venv 创建不再 command not found；Arch 包名修正（`python` / `python-pip`）；Zhenxun 教程按真实 `.env.example` 改为单条 `DB_URL` 连接串；LittlePaimon 实为独立 NoneBot2 机器人（`bot.py` 入口），从「插件」改回 `py` 类型并重写教程；go-cqhttp 配置按已装 Bot 家族自动区分 Yunzai 反向 WS(2536) 与 ZeroBot 正向 WS(6700)；Python 版本低于 3.10 给出明确警告。
- **v7.3.0** 全面体检修复：清单条目安全校验（坏目录名不再可能触发误删）；重装改为「克隆成功才替换」，失败保留旧装；自动保留 config 等配置；新增 `--uninstall`；`--verify` 支持多源逐个探测并兼容不支持 HEAD 的服务器；pnpm 安装前补 npm（Debian 分包问题）；systemd 单元路径含空格也能启动；日志自动滚动；清掉 `tsab` 残留文案，`shellcheck` 告警清零。
- **v7.2.0** 入口命令改为 `hzab`（保留 `botm`，不占用 TRSS 的 `tsab`）；已装 Bot 直达启停菜单；启停菜单新增重新安装；命令目录不在 PATH 时自动写入。
- **v7.1.0** 重写 go-cqhttp / Lagrange 教程，与 2536 实际链路对齐；新增 `--install` 非交互安装。
- **v7.0.0** 全平台化：Termux / 各 Linux 发行版 / macOS / MSYS2 / WSL；10 个 Bot、7 类协议端接入（另含链路自检）、systemd 守护、Node LTS 兜底、redis 守卫、镜像回退。

MIT
