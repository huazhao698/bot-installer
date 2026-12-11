#!/data/data/com.termux/files/usr/bin/bash
#============================================================
#  Bot 安装管理器  v6.0  ·  全平台
#  Android(Termux/ZeroTermux) / Linux(Debian·Ubuntu·CentOS·Arch·Alpine)
#  macOS(brew) / Windows(MSYS2) / WSL  ·  Docker 内可用
#  多 Bot 安装 + 多端协议接入 + 服务器 systemd 守护
#  Bot 清单从 GitHub 实时拉取：huazhao698/bot-installer
#  用法：
#    bash bot-install-termux.sh              进入菜单
#    bash bot-install-termux.sh --list       查看清单
#    bash bot-install-termux.sh --verify     检查清单地址是否可用
#    bash bot-install-termux.sh --update     刷新清单
#    bash bot-install-termux.sh --self-update 更新脚本自身
#    DRYRUN=1 bash bot-install-termux.sh     只打印将执行的命令
#  菜单里 p = 协议端管理：装 go-cqhttp / 配 Milky、Satori / 链路自检
#============================================================
NAME="Bot 安装管理器"
VERSION="6.0.0"
BUILD="20261211b"
SELF="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"

BASE="$HOME/.bots"
LOG="$BASE/install.log"
CMDPATH="$PREFIX/bin"
CMDNAME="botm"
DRYRUN="${DRYRUN:-0}"

R=$'\033[1;31m'; G=$'\033[1;32m'; Y=$'\033[1;33m'; C=$'\033[1;36m'; D=$'\033[2m'; O=$'\033[0m'

mkdir -p "$BASE"

#------------------------------------------------------------
#  自我固化：把脚本本体存一份到 ~/.bots/installer.sh
#  这样即使原文件（下载目录里的）被删，botm 仍然可用
#------------------------------------------------------------
SELFCOPY="$BASE/installer.sh"
PERSIST_SKIP=0
persist_self(){
  [ "$DRYRUN" = 1 ] && return 0
  # 用 bash <(curl ...) 跑时 $SELF 是 /dev/fd/xx，读不到完整内容，跳过备份
  if [ ! -f "$SELF" ]; then PERSIST_SKIP=1; return 0; fi
  cmp -s "$SELF" "$SELFCOPY" 2>/dev/null && return 0
  cat "$SELF" > "$SELFCOPY" 2>/dev/null && chmod +x "$SELFCOPY" 2>/dev/null
}


#------------------------------------------------------------
#  平台识别：Android / Linux / macOS / Windows-MSYS2 / WSL
#------------------------------------------------------------
OS=""; OSNAME=""; PKG=""; SUDO=""; SERVICE=""; ARCH=""; ARCH_RAW=""
detect_env(){
  local u id
  u=$(uname -s 2>/dev/null || echo unknown)
  ARCH_RAW=$(uname -m 2>/dev/null || echo unknown)
  case "$ARCH_RAW" in
    aarch64|arm64)   ARCH="arm64" ;;
    x86_64|amd64)    ARCH="amd64" ;;
    armv7*|armv8l)   ARCH="armv7" ;;
    i386|i686)       ARCH="386" ;;
    *)               ARCH="$ARCH_RAW" ;;
  esac

  if [ -n "$PREFIX" ] && printf '%s' "$PREFIX" | grep -q "com.termux"; then
    OS="termux"; PKG="pkg"; OSNAME="Android / Termux"
  else
    case "$u" in
      Darwin)
        OS="macos"; PKG="brew"; OSNAME="macOS"
        ;;
      MINGW*|MSYS*|CYGWIN*)
        OS="msys"; PKG="pacman"; OSNAME="Windows / MSYS2"
        ;;
      Linux)
        id=$(. /etc/os-release 2>/dev/null && echo "${ID:-} ${ID_LIKE:-}")
        case "$id" in
          *debian*|*ubuntu*|*kali*|*raspbian*|*deepin*) OS="debian" ;;
          *fedora*|*rhel*|*centos*|*rocky*|*alma*)      OS="redhat" ;;
          *arch*|*manjaro*|*endeavour*)                 OS="arch" ;;
          *alpine*)                                     OS="alpine" ;;
          *suse*|*opensuse*)                            OS="suse" ;;
          *)                                            OS="linux"  ;;
        esac
        case "$OS" in
          debian) PKG="apt-get" ;;
          redhat) PKG="dnf" ;;
          arch)   PKG="pacman" ;;
          alpine) PKG="apk" ;;
          suse)   PKG="zypper" ;;
          *)      PKG="" ;;
        esac
        if grep -qi microsoft /proc/version 2>/dev/null; then
          OSNAME="WSL / $OS"
        else
          OSNAME="Linux / $OS"
        fi
        ;;
      *)
        OS="unknown"; PKG=""; OSNAME="未知系统"
        ;;
    esac
  fi

  # 包管理器兜底
  if [ -n "$PKG" ] && ! command -v "$PKG" >/dev/null 2>&1; then
    case "$PKG" in
      dnf) command -v yum  >/dev/null 2>&1 && PKG="yum" ;;
      apt-get) command -v apt >/dev/null 2>&1 && PKG="apt" ;;
    esac
  fi

  # 是否需要 sudo
  if [ "$OS" != termux ] && [ "$(id -u 2>/dev/null)" != "0" ] && command -v sudo >/dev/null 2>&1; then
    SUDO="sudo"
  fi

  # 服务管理器
  if command -v systemctl >/dev/null 2>&1 && [ -d /run/systemd/system ]; then
    SERVICE="systemd"
  fi
  [ -n "$BOTM_SERVICE" ] && SERVICE="$BOTM_SERVICE"

  # 命令落地目录
  if [ "$OS" = termux ]; then
    CMDPATH="$PREFIX/bin"
  elif [ "$(id -u 2>/dev/null)" = "0" ] && [ -d /usr/local/bin ]; then
    CMDPATH="/usr/local/bin"
  elif [ -w /usr/local/bin ] 2>/dev/null; then
    CMDPATH="/usr/local/bin"
  else
    CMDPATH="$HOME/.local/bin"
  fi
}

pkgname(){   # 通用名 → 本平台包名
  local g="$1"
  case "$g" in
    node)
      case "$OS" in
        macos) echo node ;;
        msys)  echo "mingw-w64-x86_64-nodejs" ;;
        *)     echo nodejs ;;
      esac ;;
    python)
      case "$OS" in
        termux) echo python ;;
        macos)  echo python3 ;;
        msys)   echo "mingw-w64-x86_64-python" ;;
        *)      echo python3 ;;
      esac ;;
    go)
      case "$OS" in
        termux) echo golang ;;
        macos)  echo go ;;
        msys)   echo "mingw-w64-x86_64-go" ;;
        alpine) echo go ;;
        arch)   echo go ;;
        *)      echo golang ;;
      esac ;;
    redis)
      case "$OS" in
        debian) echo redis-server ;;
        *)      echo redis ;;
      esac ;;
    unzip)
      echo unzip ;;
    *)
      echo "$g" ;;
  esac
}

pkg_update(){
  case "$PKG" in
    apt|apt-get) $SUDO apt-get update -y ;;
    apk)         $SUDO apk update ;;
    pacman)      $SUDO pacman -Sy --noconfirm ;;
    brew)        brew update ;;
    *)           return 1 ;;
  esac
}

pkg_install(){
  local -a names=(); local n
  for n in "$@"; do names+=("$(pkgname "$n")"); done
  [ "${#names[@]}" -gt 0 ] || return 1
  case "$PKG" in
    pkg)     pkg install -y "${names[@]}" ;;
    pacman)  $SUDO pacman -S --noconfirm --needed "${names[@]}" ;;
    apk)     $SUDO apk add "${names[@]}" ;;
    apt|apt-get) $SUDO env DEBIAN_FRONTEND=noninteractive $PKG install -y "${names[@]}" ;;
    dnf|yum|zypper) $SUDO $PKG install -y "${names[@]}" ;;
    brew)    brew install "${names[@]}" ;;
    *)       return 2 ;;
  esac
}

# 二进制资产按平台挑选：[linux-arm64]url;[linux-amd64]url;...
pick_binurl(){
  local spec="$1" item tag url plat fallback=""
  case "$OS" in
    termux|linux|debian|redhat|arch|alpine|suse) plat="linux-$ARCH" ;;
    macos)  plat="darwin-$ARCH" ;;
    msys)   plat="win-$ARCH" ;;
    *)      plat="$OS-$ARCH" ;;
  esac
  local IFS=';'
  for item in $spec; do
    [ -n "$item" ] || continue
    case "$item" in
      \[*\]*)
        tag="${item%%]*}"; tag="${tag#[}"
        url="${item#*]}"
        [ -z "$fallback" ] && fallback="$url"
        case ",$tag," in
          *",$plat,"*) echo "$url"; unset IFS; return 0 ;;
          *",$OS,"*)   echo "$url"; unset IFS; return 0 ;;
        esac
        ;;
      *)
        echo "$item"; unset IFS; return 0
        ;;
    esac
  done
  unset IFS
  [ -n "$fallback" ] && { echo "$fallback"; return 0; }
  return 1
}

detect_env

#------------------------------------------------------------
#  输出与日志
#------------------------------------------------------------
lograw(){ printf '%s\n' "$*" >> "$LOG"; }
say(){  printf '%s[%s]%s %s\n' "$C" "$(date +%H:%M:%S)" "$O" "$*"; lograw "[$(date +%H:%M:%S)] $*"; }
ok(){   printf '%s  ✔ %s%s\n' "$G" "$*" "$O"; lograw "OK   $*"; }
warn(){ printf '%s  ! %s%s\n' "$Y" "$*" "$O"; lograw "WARN $*"; }
die(){  printf '\n%s  ✘ %s%s\n\n  日志：%s\n\n' "$R" "$*" "$O" "$LOG"; lograw "FAIL $*"; exit 1; }
cls(){  clear 2>/dev/null >&2 || printf '\033[H\033[2J\033[3J' >&2; }

#------------------------------------------------------------
#  菜单（界面走 stderr，答案走 stdout，避免被 $( ) 吞掉）
#------------------------------------------------------------
menu(){
  local title="$1" text="$2"; shift 2
  cls
  printf '\n%s%s v%s%s   %s%s%s\n' "$C" "$NAME" "$VERSION" "$O" "$Y" "$title" "$O" >&2
  printf '%s──────────────────────────────────────%s\n\n' "$D" "$O" >&2
  [ -n "$text" ] && printf '%b\n\n' "$text" >&2
  while [ $# -gt 1 ]; do printf '  %s%2s%s)  %s\n' "$G" "$1" "$O" "$2" >&2; shift 2; done
  printf '\n%s  输入编号回车（直接回车 = 0）: %s' "$Y" "$O" >&2
  local a; read -r a || return 1
  echo "${a:-0}"
}

msg(){
  printf '\n%s── %s ──%s\n%b\n' "$C" "$1" "$O" "$2" >&2
  printf '\n%s  按回车继续…%s' "$Y" "$O" >&2
  read -r _
}

confirm(){
  local a
  printf '\n%s── %s ──%s\n%b\n\n' "$C" "$1" "$O" "$2" >&2
  printf '%s  继续请输 y，其它键跳过: %s' "$Y" "$O" >&2
  read -r a
  [ "$a" = "y" ] || [ "$a" = "Y" ]
}

ask(){
  local a
  printf '\n%b\n%s  输入后回车: %s' "$2" "$Y" "$O" >&2
  read -r a || return 1
  echo "$a"
}

#------------------------------------------------------------
#  执行封装：统一走日志，DRYRUN 下只打印
#------------------------------------------------------------
step(){
  local t="$1"; shift
  local cmdstr
  cmdstr=$(printf '%s ' "$@")
  printf '\n%s▶ %s%s\n' "$C" "$t" "$O" >&2
  lograw "\$ $cmdstr"
  if [ "$DRYRUN" = 1 ]; then
    printf '%s   [模拟] %s%s\n' "$D" "$cmdstr" "$O" >&2
    return 0
  fi
  "$@" 2>&1 | tee -a "$LOG"
  return "${PIPESTATUS[0]}"
}

#------------------------------------------------------------
#  Bot 注册表
#  id|名称|类型|目录|仓库(;分隔)|二进制直链|说明
#  类型：node / py / go / plugin / bin
#------------------------------------------------------------
DEFAULT_BOTS=(
"1|TRSS-Yunzai|node|TRSS-Yunzai|https://git.trss.me/Yunzai;https://gitee.com/TimeRainStarSky/Yunzai;https://github.com/TimeRainStarSky/Yunzai||官方维护，插件生态最好，手机首选"
"2|Miao-Yunzai|node|Miao-Yunzai|https://gitee.com/yoimiya-kokomi/Miao-Yunzai;https://github.com/yoimiya-kokomi/Miao-Yunzai||喵版 Yunzai，中文文档完整"
"3|Yunzai-Bot|node|Yunzai-Bot|https://gitee.com/Le-niao/Yunzai-Bot;https://github.com/Le-niao/Yunzai-Bot||初代版本，更新较少"
"4|Adachi-BOT|node|Adachi-BOT|https://github.com/SilveryStar/Adachi-BOT||TypeScript 编写，需 ts-node，安装较重"
"5|Zhenxun|py|zhenxun_bot|https://github.com/zhenxun-org/zhenxun_bot||需 PostgreSQL 与 playwright，手机不建议"
"6|LittlePaimon|plugin|LittlePaimon|https://github.com/CMHopeSunshine/LittlePaimon||原神插件，需先有 NoneBot 环境"
"7|ZeroBot|go|ZeroBot|https://github.com/wdvxdr1123/ZeroBot||Go 框架，需自己写 main.go"
"8|go-cqhttp|bin|go-cqhttp||[linux-arm64]https://github.com/Mrs4s/go-cqhttp/releases/latest/download/go-cqhttp_linux_arm64.tar.gz;[linux-amd64]https://github.com/Mrs4s/go-cqhttp/releases/latest/download/go-cqhttp_linux_amd64.tar.gz;[linux-armv7]https://github.com/Mrs4s/go-cqhttp/releases/latest/download/go-cqhttp_linux_armv7.tar.gz;[darwin-arm64]https://github.com/Mrs4s/go-cqhttp/releases/latest/download/go-cqhttp_darwin_arm64.tar.gz;[darwin-amd64]https://github.com/Mrs4s/go-cqhttp/releases/latest/download/go-cqhttp_darwin_amd64.tar.gz;[win-amd64]https://github.com/Mrs4s/go-cqhttp/releases/latest/download/go-cqhttp_windows_amd64.zip|QQ 协议端，静态二进制，全平台可用"
"9|Lagrange.OneBot|bin|Lagrange||[linux-arm64]https://github.com/LagrangeDev/Lagrange.Core/releases/download/nightly/Lagrange.OneBot_linux-arm64_net9.0_SelfContained.tar.gz;[linux-amd64]https://github.com/LagrangeDev/Lagrange.Core/releases/download/nightly/Lagrange.OneBot_linux-x64_net9.0_SelfContained.tar.gz;[darwin-arm64]https://github.com/LagrangeDev/Lagrange.Core/releases/download/nightly/Lagrange.OneBot_osx-arm64_net9.0_SelfContained.tar.gz;[win-amd64]https://github.com/LagrangeDev/Lagrange.Core/releases/download/nightly/Lagrange.OneBot_win-x64_net9.0_SelfContained.zip|QQ 协议端，.NET 自包含，需 glibc/NET 运行时"
)

#------------------------------------------------------------
#  远程清单：每次启动从 GitHub 拉最新 Bot 地址
#  拉不到就退回本地缓存，再退回内置默认
#------------------------------------------------------------
MANIFEST_URLS=(
"https://raw.githubusercontent.com/huazhao698/bot-installer/main/bots.conf"
"https://cdn.jsdelivr.net/gh/huazhao698/bot-installer@main/bots.conf"
"https://ghproxy.net/https://raw.githubusercontent.com/huazhao698/bot-installer/main/bots.conf"
)
MANIFEST_CACHE="$BASE/bots.conf"
MANIFEST_SRC=""
BOTS=()

parse_manifest(){
  local f="$1" line id n=0 out=()
  [ -s "$f" ] || return 1
  grep -q "TRSS-Yunzai" "$f" 2>/dev/null || return 1
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in ''|'#'*) continue ;; esac
    id="${line%%|*}"
    case "$id" in ''|*[!0-9]*) continue ;; esac
    [ "$(printf '%s' "$line" | awk -F'|' '{print NF}')" -ge 5 ] || continue
    out+=("$line"); n=$((n+1))
  done < "$f"
  [ "$n" -ge 3 ] || return 1
  BOTS=("${out[@]}")
  return 0
}

load_manifest(){
  local u tmp="$BASE/.manifest.tmp"
  if [ "$DRYRUN" != 1 ] && command -v curl >/dev/null 2>&1; then
    for u in "${MANIFEST_URLS[@]}"; do
      if curl -fsSL --connect-timeout 6 --max-time 12 -o "$tmp" "$u" 2>/dev/null \
         && parse_manifest "$tmp"; then
        cp -f "$tmp" "$MANIFEST_CACHE" 2>/dev/null
        MANIFEST_SRC="$u"
        rm -f "$tmp"
        return 0
      fi
    done
    rm -f "$tmp"
  fi
  if parse_manifest "$MANIFEST_CACHE" 2>/dev/null; then
    MANIFEST_SRC="本地缓存 $MANIFEST_CACHE"
    return 0
  fi
  BOTS=("${DEFAULT_BOTS[@]}")
  MANIFEST_SRC="内置默认（未联网）"
  return 0
}


f(){ printf '%s' "$1" | cut -d'|' -f"$2"; }

#------------------------------------------------------------
#  依赖
#------------------------------------------------------------
need(){
  local cmd="$1" g="${2:-$1}" pn rc
  command -v "$cmd" >/dev/null 2>&1 && return 0
  [ -n "$PKG" ] || die "这台机器没有可用的包管理器，请手动安装 $cmd"
  pn=$(pkgname "$g")
  printf '\n%s需要安装 %s（%s %s）…%s\n' "$Y" "$cmd" "$PKG" "$pn" "$O" >&2
  if [ "$DRYRUN" = 1 ]; then
    printf '%s   [模拟] %s install %s%s\n' "$D" "$PKG" "$pn" "$O" >&2
    return 0
  fi
  lograw "\$ $PKG install $pn"
  pkg_install "$g" 2>&1 | tee -a "$LOG"
  hash -r
  command -v "$cmd" >/dev/null 2>&1 && { ok "$cmd 已就绪"; return 0; }

  warn "首次安装未成功，更新软件源索引后重试"
  pkg_update 2>&1 | tee -a "$LOG" || warn "索引更新失败，继续尝试安装"
  pkg_install "$g" 2>&1 | tee -a "$LOG"
  hash -r
  command -v "$cmd" >/dev/null 2>&1 || die "$cmd 仍不可用。手动执行：$(pkgname "$g")"
}

ensure_pnpm(){
  command -v pnpm >/dev/null 2>&1 && return 0
  printf '\n%s安装 pnpm（统一用 npm 装，别用系统包管理器装 pnpm）…%s\n' "$Y" "$O" >&2
  [ "$DRYRUN" = 1 ] && return 0
  npm i -g pnpm >>"$LOG" 2>&1 || npm i -g pnpm@latest >>"$LOG" 2>&1 \
    || die "pnpm 安装失败，检查网络后重试"
  hash -r
  command -v pnpm >/dev/null 2>&1 || die "pnpm 装完仍找不到，检查 npm 全局路径"
}

#------------------------------------------------------------
#  仓库拉取（多源回退 + 落地校验）
#------------------------------------------------------------
clone_repo(){
  local dir="$HOME/$1" repos="$2" u
  local IFS=';'
  for u in $repos; do
    [ -n "$u" ] || continue
    rm -rf "$dir"
    step "拉取代码：$u" git clone --depth 1 "$u" "$dir"
    if [ "$DRYRUN" = 1 ]; then ok "（模拟）跳过落地校验"; return 0; fi
    if [ -d "$dir" ]; then ok "代码已就位"; return 0; fi
    warn "该源未落地，换下一个"
  done
  unset IFS
  die "所有代码源均失败，请检查网络"
}

write_start(){
  local dir="$HOME/$1" cmd="$2"
  [ "$DRYRUN" = 1 ] && { printf '%s   [模拟] 写 start.sh：%s%s\n' "$D" "$cmd" "$O" >&2; return 0; }
  printf '#!/usr/bin/env bash\ncd "$(dirname "$0")"\n%s\n' "$cmd" > "$dir/run.sh"
  chmod +x "$dir/run.sh" 2>/dev/null
  printf '#!/usr/bin/env bash\ncd "$(dirname "$0")"\nbash ./run.sh\nexec bash\n' > "$dir/start.sh"
  chmod +x "$dir/start.sh" 2>/dev/null
}

#------------------------------------------------------------
#  各类型安装器
#------------------------------------------------------------
inst_node(){
  local name="$1" dir="$2" repos="$3"
  need git git; need node nodejs; ensure_pnpm
  clone_repo "$dir" "$repos"
  [ "$DRYRUN" = 1 ] || cd "$HOME/$dir" || die "进不去 $dir"
  if [ "$DRYRUN" = 1 ] || [ -f pnpm-lock.yaml ] || [ -f package.json ]; then
    step "安装 Node 依赖（首次较慢）" pnpm i
    [ "${PIPESTATUS[0]}" = 0 ] || warn "pnpm i 有报错，可稍后进目录重跑"
  fi
  if [ -f app.ts ] || [ -f tsconfig.json ]; then
    write_start "$dir" "pnpm start"
  else
    write_start "$dir" "node app"
  fi
  ok "启动脚本：~/$dir/start.sh"
}

inst_py(){
  local name="$1" dir="$2" repos="$3"
  need git git; need python python
  clone_repo "$dir" "$repos"
  [ "$DRYRUN" = 1 ] || cd "$HOME/$dir" || die "进不去 $dir"
  step "创建虚拟环境" python -m venv .venv
  if [ "$DRYRUN" = 1 ] || [ -f requirements.txt ]; then
    step "安装 Python 依赖（可能很慢）" .venv/bin/pip install -r requirements.txt
  else
    step "安装 Python 依赖" .venv/bin/pip install -e .
  fi
  if [ -f bot.py ]; then
    write_start "$dir" '.venv/bin/python bot.py'
  else
    write_start "$dir" '.venv/bin/python -m zhenxun'
  fi
  warn "Zhenxun 还需 PostgreSQL：pkg install postgresql 并建库；否则启动会失败"
}

inst_go(){
  local name="$1" dir="$2" repos="$3"
  need git git; need go golang
  clone_repo "$dir" "$repos"
  [ "$DRYRUN" = 1 ] || cd "$HOME/$dir" || die "进不去 $dir"
  step "拉取 Go 依赖" go mod download
  write_start "$dir" 'go run .'
  warn "ZeroBot 是框架，仓库里没有 main.go，需自己写入口后才能 go run"
}

inst_plugin(){
  local name="$1" dir="$2" repos="$3"
  need git git
  clone_repo "$dir" "$repos"
  msg "插件安装" "已拉取到 ~/$dir\n\n这是插件，不能单独启动。\n把它整个目录放进目标 Bot 的 plugins 目录即可加载。"
}

inst_bin(){
  local name="$1" dir="$2" spec="$3" url ext exe
  url=$(pick_binurl "$spec") || die "$name 没有适配当前平台（$OS / $ARCH）的二进制"
  need curl curl
  case "$url" in *.zip) need unzip unzip ;; *) need tar tar ;; esac
  case "$url" in
    *.tar.gz) ext="tar.gz" ;;
    *.zip)    ext="zip" ;;
    *)        ext="${url##*.}" ;;
  esac
  say "平台 $OSNAME / $ARCH → ${url##*/}"
  if [ "$DRYRUN" = 1 ]; then
    printf '%s   [模拟] curl -o %s/pkg.%s %s%s\n' "$D" "$HOME/$dir" "$ext" "$url" "$O" >&2
    write_start "$dir" "./$name"
    return 0
  fi
  mkdir -p "$HOME/$dir" || die "建不了目录 $HOME/$dir"
  step "下载 $name" curl -fL --retry 3 --connect-timeout 15 -o "$HOME/$dir/pkg.$ext" "$url"
  [ -s "$HOME/$dir/pkg.$ext" ] || die "下载失败：$url"
  case "$url" in
    *.zip) step "解压" unzip -o -q "$HOME/$dir/pkg.zip" -d "$HOME/$dir" ;;
    *)     step "解压" tar -xzf "$HOME/$dir/pkg.tar.gz" -C "$HOME/$dir" ;;
  esac
  rm -f "$HOME/$dir/pkg."*
  exe=$(ls -1 "$HOME/$dir/go-cqhttp" "$HOME/$dir/go-cqhttp.exe" \
        "$HOME/$dir/Lagrange.OneBot" "$HOME/$dir/Lagrange.OneBot.exe" \
        "$HOME/$dir"/*/Lagrange.OneBot "$HOME/$dir"/*/Lagrange.OneBot.exe \
        "$HOME/$dir"/*/go-cqhttp "$HOME/$dir"/*/go-cqhttp.exe 2>/dev/null | head -1)
  [ -n "$exe" ] && chmod +x "$exe" 2>/dev/null
  ok "可执行文件：${exe:-未找到，请手动确认}"
  case "$name" in
    go-cqhttp)   warn "配置请回到菜单 p 由脚本生成，不要用它的交互式向导" ;;
    Lagrange*)   warn "Lagrange 依赖 glibc：Termux 下报 not found 属正常，换 go-cqhttp 或上 proot" ;;
  esac
  if [ -n "$exe" ]; then
    write_start "$dir" "./$(basename "$exe")"
  fi
}

#------------------------------------------------------------
#  安装主流程
#------------------------------------------------------------
do_install(){
  local line="$1" id name kind dir repos binurl note proto pname=""
  id=$(f "$line" 1); name=$(f "$line" 2); kind=$(f "$line" 3)
  dir=$(f "$line" 4); repos=$(f "$line" 5); binurl=$(f "$line" 6); note=$(f "$line" 7)

  pname="待配置"
  ptip="装完会问你要不要立刻接协议端；也可随时在主菜单按 p 进入协议端管理。"

  confirm "确认安装 $name" "类型：$kind\n目录：~/$dir\n说明：$note\n协议端：$pname\n\n开始安装？" || return

  say "开始安装 $name"
  case "$kind" in
    node)   inst_node   "$name" "$dir" "$repos" ;;
    py)     inst_py     "$name" "$dir" "$repos" ;;
    go)     inst_go     "$name" "$dir" "$repos" ;;
    plugin) inst_plugin "$name" "$dir" "$repos" ;;
    bin)    inst_bin    "$name" "$dir" "$binurl" ;;
    *)      die "未知类型 $kind" ;;
  esac

  printf 'BOT=%s\nDIR=%s\nKIND=%s\nPROTO=%s\n' "$name" "$dir" "$kind" "$pname" > "$BASE/current.conf"
  write_launcher
  write_guide "$dir" "$name"
  if [ "$kind" = plugin ]; then
    msg "安装完成" "已拉取：$name → ~/$dir\n\n这是插件，请放进目标 Bot 的 plugins 目录"
    return
  fi
  msg "安装完成" "已安装：$name\n目录：~/$dir\n协议端：$pname\n\n接入方法：\n$ptip\n\n使用教程：~/$dir/使用教程.txt（菜单里选 7 也能看）\n启动：菜单里选它 → 启动，或直接 bash ~/$dir/start.sh"
  if confirm "接协议端" "现在就给它接 QQ / 其他平台吗？\n之后也能从主菜单选 p 进入"; then
    proto_menu
  fi
}

#------------------------------------------------------------
#  各 Bot 的《使用教程.txt》
#------------------------------------------------------------
write_guide(){
  local dir="$HOME/$1" name="$2" f
  if [ "$DRYRUN" = 1 ]; then
    printf '%s   [模拟] 写使用教程 → ~/%s/使用教程.txt%s\n' "$D" "$1" "$O" >&2
    return 0
  fi
  mkdir -p "$dir" 2>/dev/null
  f="$dir/使用教程.txt"
  case "$name" in

TRSS-Yunzai)
cat > "$f" <<'EOF'
========================================
 使用教程（TRSS-Yunzai v3）
========================================

注意：v3 之后没有 #登录 / #QQ设置 了。
      QQ 登录交给"协议端"去做，Bot 自己只负责收发消息。

第 1 步：确认环境
    cd ~/{DIR}
    node -v
 能打印版本号（v20 以上）就正常。

第 2 步：启动 Bot
    bash start.sh
 看到这两行算起来：
    [HTTP] 监听 0.0.0.0:2536
    插件加载完成 xx 个
 最关键的是这一行，它告诉你协议端该往哪连：
    连接地址：ws://localhost:2536/[OneBotv11]

第 3 步：接 QQ（协议端）
 另开一个终端，回到本脚本菜单按 p 进「协议端管理」：
   p → 1) go-cqhttp → 填机器人 QQ 号
 脚本会自动写好 config.yml，里面已经指到
   ws://127.0.0.1:2536/OneBotv11
 然后：
   cd ~/go-cqhttp && ./go-cqhttp
 扫码登录，看到「反向 WS 已连接」就接上了。

第 4 步：验证
 在群里 @机器人 发：
    #帮助
 能返菜单即全链路通。

第 5 步：先用终端自查（可选）
 Bot 前台运行时，直接在终端敲 #帮助，
 有回复说明 Bot 本身没问题，问题只在协议端。

第 6 步：装插件
    #安装插件 <插件名>
 或把插件放进 ~/{DIR}/plugins/ 后重启。

常见问题
 1) 启动报 Cannot find module
    cd ~/{DIR} && pnpm i
 2) 协议端一直重连
    Bot 没起来，或端口不是 2536；看 Bot 那行的「连接地址」
 3) 想接微信 / Milky / Satori
    菜单按 p，里面按平台分开写了步骤和可行性
 4) 想看实时日志
    前台启动就是日志；后台启动看 ~/.bots/{DIR}.out
EOF
;;

Miao-Yunzai)
cat > "$f" <<'EOF'
========================================
 使用教程（Miao-Yunzai 喵版）
========================================

它和 TRSS-Yunzai 不是一套东西：喵版自带 icqq，
可以直接在聊天里登录 QQ，不需要额外的协议端。

第 1 步：确认环境
    cd ~/{DIR}
    node -v
 需要 v18 以上。

第 2 步：启动
    bash start.sh
 第一次启动会自动装 redis 相关依赖，看到
    [Redis] 连接成功
 就对了。

第 3 步：登录 QQ
 私聊机器人 QQ 号，或在群里发：
    #登录
 按提示扫码或输密码。
 也可以用密码方式：
    #QQ设置 QQ号:密码:1

第 4 步：验证
    #帮助
 有菜单即通。

第 5 步：装插件
    #安装插件 <插件名>
 或放进 ~/{DIR}/plugins/ 后重启。

常见问题
 1) 报 Cannot find module
    cd ~/{DIR} && pnpm i
 2) 登录一直转圈
    icqq 风控，换网络或改用扫码
 3) 想用 go-cqhttp 这类协议端
    菜单按 p，装好后让协议端连 Bot（喵版需装 OneBot 插件）
EOF
;;

Yunzai-Bot)
cat > "$f" <<'EOF'
========================================
 使用教程（Yunzai-Bot 原版）
========================================
这是最早的一版，配置方式和新版不同，按下面走。

第 1 步：改配置文件
    cd ~/{DIR}
    ls config/
 打开 config/config.yaml（可用 nano 或无 root 的文本编辑器）：
    nano config/config.yaml
 必填项：
    qq: 你的机器人QQ号
    masterQQ: 你的主号QQ（管理员）
    redis.host: 127.0.0.1

第 2 步：启动 redis
    redis-server --daemonize yes

第 3 步：启动 Bot
    bash start.sh
 看到「已连接 Redis」「登录成功」之类字样就正常。

第 4 步：登录
 首次启动会在终端里提示扫码，用手机 QQ 扫即可。
 之后凭据会保存在 data/ 下，一般不用重复登录。

第 5 步：验证
 私聊 Bot 发 #帮助，有回菜单即成功。

常见问题
 1) 提示 yaml 解析错误：检查缩进，YAML 必须用空格不能用 Tab
 2) 提示端口占用：pkill -f "node app" 后重开
EOF
;;

Adachi-BOT)
cat > "$f" <<'EOF'
========================================
 使用教程（Adachi-BOT）
========================================
它是 TypeScript 项目，靠 ts-node 直接跑，启动比 Node 项目慢一些。

第 1 步：确认依赖
    cd ~/{DIR}
    ls node_modules | head
 如果目录不存在或为空：
    pnpm i

第 2 步：生成配置
 首次运行会自动生成 config 目录与默认配置：
    pnpm start
 出现配置缺失提示时，按提示补：
    config/database.yaml   数据库（默认 sqlite 即可）
    config/common.yaml     机器人 QQ 号与管理员

第 3 步：启动
    bash start.sh
 或
    pnpm start
 看到「登录成功 / 已连接」即正常。

第 4 步：验证
 私聊 Bot 发 #help，有回复即通。

常见问题
 1) 报 tsconfig 相关错误：删掉 node_modules 重装 pnpm i
 2) 提示 node 版本过低：需要 Node 16 以上，pkg install nodejs 即可
EOF
;;

Zhenxun)
cat > "$f" <<'EOF'
========================================
 使用教程（Zhenxun 绪山真寻 Bot）
========================================
注意：它必须配 PostgreSQL，纯手机端比较吃资源，能跑但慢。

第 1 步：装 PostgreSQL
    pkg install -y postgresql
    mkdir -p $PREFIX/var/lib/postgresql
    initdb $PREFIX/var/lib/postgresql
    pg_ctl -D $PREFIX/var/lib/postgresql start
    createuser -s zhenxun
    createdb -O zhenxun zhenxun

第 2 步：配置 .env
    cd ~/{DIR}
    cp .env.example .env
    nano .env
 需要改的关键项：
    DRIVER=~fastapi
    SUPERUSERS=["你的QQ号"]
    POSTGRESQL_HOST=127.0.0.1
    POSTGRESQL_USER=zhenxun
    POSTGRESQL_PASSWORD=留空或你设置的密码
    POSTGRESQL_DATABASE=zhenxun

第 3 步：启动
    bash start.sh
 等价于：
    .venv/bin/python -m zhenxun
 首次启动会自动建表，看到「Running on http://127.0.0.1:8080」即成功。

第 4 步：接入 QQ
 它需要 OneBot 协议端（go-cqhttp 或 NapCat），
 在协议端里把上报地址填成 http://127.0.0.1:8080/onebot/v11/ws

第 5 步：验证
 私聊发 帮助，有回复即通。

常见问题
 1) 报 asyncpg 连接失败：确认 pg_ctl start 已执行且 .env 里账号密码对
 2) 报 playwright 缺浏览器：python -m playwright install chromium（很占空间）
EOF
;;

LittlePaimon)
cat > "$f" <<'EOF'
========================================
 使用教程（LittlePaimon 小派蒙插件）
========================================
这是插件，不能单独启动，必须挂在已有 Bot 下。

第 1 步：确认已有 Bot
 先用本脚本装好 TRSS-Yunzai / Miao-Yunzai 或 NoneBot 环境。

第 2 步：放进插件目录
    cp -r ~/LittlePaimon ~/TRSS-Yunzai/plugins/
 （把 TRSS-Yunzai 换成你实际用的 Bot 目录名）

第 3 步：装依赖并重启
    cd ~/TRSS-Yunzai
    pnpm i
    bash start.sh

第 4 步：验证
 群里发 #帮助，能看到「原神」相关菜单即加载成功。

第 5 步：配置
 部分功能需要米游社 Cookie，按插件提示发送对应指令绑定。

常见问题
 1) 启动报插件加载失败：多半是版本不匹配，删掉插件目录重新拉最新版
 2) 功能报错但没有菜单：依赖没装全，进 Bot 目录重跑 pnpm i
EOF
;;

ZeroBot)
cat > "$f" <<'EOF'
========================================
 使用教程（ZeroBot 框架）
========================================
重要：ZeroBot 是「框架」不是成品 Bot，仓库里没有 main.go，
      必须自己写一个入口文件才能跑起来。

第 1 步：确认 Go 环境
    cd ~/{DIR}
    go version

第 2 步：写入口文件
    nano main.go
 粘贴最小示例（按需改端口与 QQ）：

    package main

    import (
        "github.com/wdvxdr1123/ZeroBot"
        "github.com/wdvxdr1123/ZeroBot/driver"
    )

    func main() {
        zero.OnCommand("ping").Handle(func(ctx *zero.Ctx) {
            ctx.Send("pong")
        })
        zero.Run(&zero.Config{
            NickName:      []string{"bot"},
            CommandPrefix: "/",
            SuperUsers:    []int64{你的QQ号},
            Driver: []zero.Driver{
                driver.NewWebSocketClient("ws://127.0.0.1:6700", ""),
            },
        })
    }

第 3 步：拉依赖并编译
    go mod tidy
    go build -o zerobot .

第 4 步：先起协议端
 用本脚本装 go-cqhttp，让它监听 ws://127.0.0.1:6700

第 5 步：启动
    ./zerobot
 或
    bash start.sh

第 6 步：验证
 群里发 /ping，收到 pong 即全链路打通。

常见问题
 1) 编译报 driver 包找不到：go mod tidy 没跑成功，检查网络与 GOPROXY
 2) 连不上 ws：先确认 go-cqhttp 已启动并监听 6700
EOF
;;

go-cqhttp)
cat > "$f" <<'EOF'
========================================
 使用教程（go-cqhttp 协议端）
========================================
go-cqhttp 是「协议端」，负责登录 QQ 并把消息转给 Bot，
它自己不聊天，要配合 Yunzai 等 Bot 使用。

第 1 步：生成配置
    cd ~/{DIR}
    ./go-cqhttp
 首次运行会问你怎么生成配置文件，选：
    2) 快速创建
 然后按提示输入机器人 QQ 号与密码。

第 2 步：改配置（关键）
    nano config.yml
 需要确认的几项：
    account:
      uin: 机器人QQ号
      password: 密码（留空则扫码登录）
    message:
      post-format: array
    servers:
      - http:
          host: 127.0.0.1
          port: 5700
      - ws:
          host: 127.0.0.1
          port: 6700

第 3 步：启动
    ./go-cqhttp
 出现二维码时用手机 QQ 扫码，或按提示滑块验证。
 看到「已连接至服务器」即登录成功。

第 4 步：让 Bot 连上来
 Yunzai 系：确保 Bot 配置里的 ws 地址是 ws://127.0.0.1:6700
 启动 Bot 后，go-cqhttp 这边会打印「已连接」的 ws 客户端。

第 5 步：验证
 在群里 @机器人 发 #帮助，Bot 有回复即通。

常见问题
 1) 登录失败提示版本过低：go-cqhttp 已归档，建议改用 NapCat
 2) 扫码后一直转圈：关掉 VPN 再试，风控多半和 IP 有关
 3) 端口冲突：改 config.yml 里的 5700/6700 为其它端口
EOF
;;

Lagrange.OneBot)
cat > "$f" <<'EOF'
========================================
 使用教程（Lagrange.OneBot 协议端）
========================================
注意：它是 .NET 自包含程序，依赖 glibc，
      纯 Termux 下大概率报 "not found"，需要在 proot 容器里运行。

第 1 步：先判断能不能跑
    cd ~/{DIR}
    ls
    ./Lagrange.OneBot
 如果报 cannot execute / not found，说明缺 glibc，
 请在本脚本装好的 Arch/proot 容器里执行后续步骤。

第 2 步：生成配置
    ./Lagrange.OneBot
 首次运行会生成 appsettings.json，编辑它：
    nano appsettings.json
 关键项：
    Account.Uin        机器人QQ号
    Account.Password   密码，留空则扫码
    SignServerUrl      签名服务地址（没有就留空）
    QrCode             设为 true 直接在终端出二维码

第 3 步：启动并登录
    ./Lagrange.OneBot
 终端出现二维码后用手机 QQ 扫码。

第 4 步：接入 Bot
 默认 OneBot 服务监听 ws://127.0.0.1:8081
 把 Yunzai 的 ws 地址改成这个端口。

第 5 步：验证
 群里 @机器人 发 #帮助，有回复即通。

常见问题
 1) 执行权限不足：chmod +x Lagrange.OneBot
 2) 提示缺 libicu：proot 容器内 pacman -S icu
 3) 登录风控：换网络环境或改用扫码登录
EOF
;;

*)
cat > "$f" <<'EOF'
========================================
 使用教程
========================================
第 1 步：进入目录
    cd ~/{DIR}

第 2 步：启动
    bash start.sh

第 3 步：查看输出
 前台启动时输出就在屏幕上；后台启动的输出在 ~/.bots/{DIR}.out

第 4 步：停止
 前台按 Ctrl+C；后台用 tmux kill-session -t bot
EOF
;;
  esac
  sed -i "s#{DIR}#$1#g" "$f" 2>/dev/null
  ok "使用教程：~/$1/使用教程.txt"
}

write_launcher(){
  [ "$DRYRUN" = 1 ] && return 0
  persist_self
  local target="$SELFCOPY"
  [ -f "$target" ] || target="$SELF"
  mkdir -p "$CMDPATH" 2>/dev/null
  printf '#!/usr/bin/env bash\nexec bash "%s" "$@"\n' "$target" > "$CMDPATH/$CMDNAME" 2>/dev/null
  chmod +x "$CMDPATH/$CMDNAME" 2>/dev/null
}


#------------------------------------------------------------
#  Linux 服务器：装成 systemd 服务（开机自启、崩溃自动拉起）
#------------------------------------------------------------
install_service(){
  local name="$1" dir="$2" slug unit
  if [ "$SERVICE" != systemd ]; then
    msg "当前环境不支持" "没有检测到 systemd（$OSNAME）。\n服务器上临时跑用菜单 2 后台启动；长期跑建议用 tmux。"
    return
  fi
  [ -f "$dir/run.sh" ] || { warn "没有 run.sh，先重新安装这个 Bot"; return; }
  slug=$(printf '%s' "${dir#$HOME/}" | tr '/' '-' | tr 'A-Z' 'a-z')
  unit="${UNITDIR:-/etc/systemd/system}/bot-$slug.service"
  confirm "安装为系统服务" "写入 $unit\n开机自启 + 崩溃自动重启\n\n继续？" || return
  if [ "$DRYRUN" = 1 ]; then
    printf '%s   [模拟] 写 %s 并 systemctl enable --now bot-%s%s\n' "$D" "$unit" "$slug" "$O" >&2
    return 0
  fi
  $SUDO tee "$unit" >/dev/null <<EOF
[Unit]
Description=Bot $name
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=$(id -un)
WorkingDirectory=$dir
ExecStart=/usr/bin/env bash $dir/run.sh
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF
  $SUDO systemctl daemon-reload
  $SUDO systemctl enable --now "bot-$slug"
  ok "已安装并启动：bot-$slug"
  msg "系统服务" "服务名：bot-$slug\n状态：systemctl status bot-$slug\n日志：journalctl -u bot-$slug -f\n停止：systemctl stop bot-$slug\n卸载：systemctl disable --now bot-$slug && rm $unit"
}

#------------------------------------------------------------
#  已装 Bot 的操作菜单
#------------------------------------------------------------
bot_menu(){
  local name="$1" dir="$HOME/$2" kind="$3"
  local act
  while true; do
    act=$(menu "$name" "目录：$dir" \
      1 "前台启动（Ctrl+C 退出）" \
      2 "后台启动（关掉终端也继续跑）" \
      3 "更新代码与依赖" \
      4 "查看运行输出" \
      5 "协议端管理（接 QQ / 多平台）" \
      6 "查看启动脚本" \
      7 "查看使用教程" \
      8 "装成系统服务（Linux 服务器）" \
      9 "删除这个 Bot" \
      0 "返回上级") || return
    case "$act" in
      0|"") return ;;
      1) [ -f "$dir/start.sh" ] && { cls; bash "$dir/start.sh"; } || warn "没有 start.sh，先重新安装" ;;
      2) if [ -f "$dir/start.sh" ]; then
           if command -v tmux >/dev/null 2>&1; then
             tmux kill-session -t bot 2>/dev/null
             tmux new -d -s bot "bash '$dir/start.sh'"
             msg "后台启动" "已在 tmux 会话 bot 运行\n查看：tmux attach -t bot"
           else
             nohup bash "$dir/start.sh" > "$BASE/$2.out" 2>&1 &
             msg "后台启动" "已后台运行\n输出：$BASE/$2.out"
           fi
         else warn "没有 start.sh"; fi ;;
      3) if [ -d "$dir/.git" ]; then
           cd "$dir" && step "更新代码" git pull --rebase --autostash
           case "$kind" in
             node) ensure_pnpm; step "更新依赖" pnpm i ;;
             py)   [ -x .venv/bin/pip ] && step "更新依赖" .venv/bin/pip install -r requirements.txt ;;
             go)   step "更新依赖" go mod download ;;
           esac
           msg "更新完成" "重启后生效"
         else warn "不是 git 仓库，无法更新"; fi ;;
      4) if [ -f "$BASE/$2.out" ]; then
           cls; tail -n 60 "$BASE/$2.out"; printf '\n%s按回车返回%s' "$Y" "$O"; read -r _
         elif command -v tmux >/dev/null 2>&1 && tmux has-session -t bot 2>/dev/null; then
           cls; tmux capture-pane -p -t bot -S -60; printf '\n%s按回车返回%s' "$Y" "$O"; read -r _
         else warn "暂无输出，可能还没启动过" ; fi ;;
      5) proto_menu ;;
      6) if [ -f "$dir/start.sh" ]; then cls; cat "$dir/start.sh"; printf '\n%s按回车返回%s' "$Y" "$O"; read -r _
         else warn "还没有 start.sh"; fi ;;
      7) if [ -f "$dir/使用教程.txt" ]; then
           cls; cat "$dir/使用教程.txt"; printf '\n%s按回车返回%s' "$Y" "$O"; read -r _
         else warn "还没有教程文件，重新安装可生成"; fi ;;
      8) install_service "$name" "$dir" ;;
      9) if confirm "删除 $name" "将执行 rm -rf $dir\n不可恢复，确定？"; then
           rm -rf "$dir"; ok "已删除"; return
         fi ;;
    esac
  done
}

#------------------------------------------------------------
#  协议端管理（多端接入）
#  依据 TRSS-Yunzai v3.1.3 实源码：
#    OneBotv11 : Bot 自己当 WebSocket 服务端
#                 协议端反向连 ws://127.0.0.1:2536/OneBotv11
#    Milky     : config/config/milky.yaml  enable + host/port
#    Satori    : config/config/satori.yaml enable + 端点
#    ComWeChat : 需 Windows 版微信，手机上跑不了
#    stdin     : 终端里直接跟 Bot 说话，零配置
#------------------------------------------------------------
PROTO_API_PORT=2536
PROTO_API_PATH="/OneBotv11"
PROTO_LIST=(
"1|go-cqhttp|Termux 原生可用|QQ 协议端，静态二进制，手机直接能跑"
"2|Lagrange.OneBot|需 proot（glibc）|QQ 协议端，.NET 自包含包"
"3|NapCat|需 Linux 环境|QQ 协议端，要 Linux 版 QQ 陪跑"
"4|Milky|配置注入|只写 Bot 侧配置，连现成的 Milky 服务端"
"5|Satori|配置注入|只写 Bot 侧配置，连现成的 Satori 服务端"
"6|ComWeChat 微信|手机不支持|要 Windows + 指定版本微信"
"7|stdin 终端调试|零配置|终端里直接跟 Bot 对话"
)
PROTO_ITEMS=()
for _p in "${PROTO_LIST[@]}"; do
  PROTO_ITEMS+=("$(printf '%s' "$_p" | cut -d'|' -f1)" "$(printf '%s' "$_p" | cut -d'|' -f2)  $(printf '%s' "$_p" | cut -d'|' -f3)")
done
unset _p

proto_host(){
  local d
  for d in TRSS-Yunzai Miao-Yunzai Yunzai-Bot; do
    [ -d "$HOME/$d" ] && { echo "$d"; return 0; }
  done
  return 1
}

yaml_set(){
  local f="$1" k="$2" v="$3"
  [ -f "$f" ] || return 1
  [ "$DRYRUN" = 1 ] && { printf '%s   [模拟] yaml %s: %s → %s%s\n' "$D" "$k" "$(basename "$f")" "$v" "$O" >&2; return 0; }
  awk -v k="$k" -v v="$v" '
    { if (!d && $0 ~ "^[ \t]*"k":") { match($0,/^[ \t]*/); print substr($0,1,RLENGTH) k ": " v; d=1; next } print }
  ' "$f" > "$f.tmp" 2>/dev/null && mv "$f.tmp" "$f" 2>/dev/null
}

proto_guide(){  # $1 = 协议端键名
  local f="$BASE/协议端-$1-教程.txt"
  [ "$DRYRUN" = 1 ] && return 0
  case "$1" in
gocq)
cat > "$f" <<'EOF'
========================================
 go-cqhttp 接入教程（手机端唯一开箱即用的协议端）
========================================

它是什么：一个能登录 QQ 的程序，自己不会聊天，
          负责把你的 QQ 号接到 Bot 上。

第 1 步：确认 Bot 已经跑起来
 在本脚本菜单里进 TRSS-Yunzai → 前台启动，
 看到 [HTTP] 监听 0.0.0.0:2536 再继续。

第 2 步：配置已由脚本写好
 文件：~/go-cqhttp/config.yml
 关键一行：
   ws-reverse: universal: ws://127.0.0.1:2536/OneBotv11
 这就是 TRSS-Yunzai 的接入点，不要改端口。

第 3 步：启动
   cd ~/go-cqhttp
   ./go-cqhttp
 首次会提示登录，按提示扫码或输密码。
 看到「已连接至服务器 / 反向 WS 已连接」即成功。

第 4 步：验证
 在群里 @机器人 发 #帮助，有菜单就是全链路通了。

常见问题
 1) 一直重连：Bot 没起来，或端口不是 2536
 2) 登录提示版本过低：go-cqhttp 已归档，改用 Lagrange（需 proot）
 3) 二维码刷不出来：关掉代理再试
EOF
;;
lagrange)
cat > "$f" <<'EOF'
========================================
 Lagrange.OneBot 接入教程（需 proot）
========================================

为什么需要 proot：它是 .NET 自包含程序，依赖 glibc，
纯 Termux 里执行会报 not found。请在本机 proot 容器内运行。

第 1 步：进容器
   cd ~/Lagrange
   ./Lagrange.OneBot
 报错 not found 就说明要进 proot，别硬试。

第 2 步：配置已由脚本写好
 文件：~/Lagrange/appsettings.json
 关键段：
   "Implementations": [{ "Type": "ReverseWebSocket",
     "Host": "127.0.0.1", "Port": 2536, "Suffix": "/OneBotv11" }]
 这就是 TRSS-Yunzai 的接入点。

第 3 步：登录
 直接运行 ./Lagrange.OneBot，终端出二维码，用手机 QQ 扫。
 账号密码也可写在 appsettings.json 的 Account 里。

第 4 步：验证
 群里 @机器人 发 #帮助。

常见问题
 1) 执行权限：chmod +x Lagrange.OneBot
 2) 缺 libicu：容器内 pacman -S icu
 3) 二维码不显示：把 QrCode.Console 设为 true
EOF
;;
napcat)
cat > "$f" <<'EOF'
========================================
 NapCat 接入教程（手机端限制说明）
========================================

结论先说：NapCat 依赖 Linux 版 QQ 客户端，
纯 Termux 装不起来，Android 上也没有对应的 QQ NT。

可行的三条路
 1) 换 go-cqhttp（本脚本第 8 项），手机直接能跑
 2) 用电脑/服务器跑 NapCat，手机上的 Bot 连它的地址：
      ws://电脑IP:2536/OneBotv11
    注意把 127.0.0.1 换成电脑局域网 IP，并放行防火墙
 3) 装 proot 容器后在里面折腾 Linux QQ（不推荐，很折腾）

NapCat 侧要填的地址（如果你在别处跑）
 反向 WebSocket：ws://<Bot所在IP>:2536/OneBotv11
EOF
;;
milky)
cat > "$f" <<'EOF'
========================================
 Milky 接入教程（配置注入）
========================================

Milky 是 TRSS-Yunzai v3 自带的一种适配器，
Bot 会主动去连 Milky 服务端。

第 1 步：确认 Bot 配置已开启
 文件：~/TRSS-Yunzai/config/config/milky.yaml
 脚本已把 enable 改成 true，并写入 host / port。

第 2 步：把 Milky 服务端跑起来
 Milky 服务端不在本脚本范围内（一般跑在电脑或服务器上）。
 它监听 3000 端口即可。

第 3 步：重启 Bot
 改完配置必须重启，config 有热更新但适配器开关不会生效。

第 4 步：验证
 群里发 #帮助，有回复即通。

常见问题
 1) 连不上：host 写 127.0.0.1 但服务端在另一台机器 → 改成对方 IP
 2) enable 是 true 但没反应：重启 Bot
EOF
;;
satori)
cat > "$f" <<'EOF'
========================================
 Satori 接入教程（配置注入）
========================================

Satori 是跨平台协议标准，TRSS-Yunzai 内置适配器。

第 1 步：确认配置
 文件：~/TRSS-Yunzai/config/config/satori.yaml
 脚本已开启 enable，并写入：
   http_endpoint: http://127.0.0.1:5140/satori/v1
   ws_endpoint:   ws://127.0.0.1:5140/satori/v1/events

第 2 步：跑 Satori 服务端
 常见的是 server-satori / liteloader，默认 5140。
 服务端里再去接入 QQ、TG、Discord 等平台。

第 3 步：重启 Bot 并验证
 群里发 #帮助。

常见问题
 1) 端口不对：以你服务端实际端口为准，改这两行即可
 2) token 不匹配：两端 token 必须一致
EOF
;;
comwechat)
cat > "$f" <<'EOF'
========================================
 ComWeChat 微信接入（手机不支持）
========================================

原因很简单：ComWeChat 走的是注入 Windows 版微信进程，
Android 上既没有这个微信，也没有注入条件。

想接微信的可行做法
 1) 在 Windows 电脑上跑 ComWeChat，Bot 仍留在手机，
    把 ws 地址指向电脑 IP
 2) 直接用支持微信的平台（如 Satori 服务端）中转

手机端本脚本不提供一键安装，避免你装半天发现跑不起来。
EOF
;;
stdin)
cat > "$f" <<'EOF'
========================================
 stdin 终端调试（零配置）
========================================

TRSS-Yunzai 自带 stdin 适配器，
不用登录任何平台，直接在终端里跟 Bot 对话，用来验证插件是否正常。

用法
 1) 在 TRSS-Yunzai 目录前台启动：bash start.sh
 2) 直接敲命令，例如：
      #帮助
      #版本
 3) 有回复说明 Bot 本体和插件都没问题，
    接不上 QQ 时先用它排除 Bot 自身的毛病。
EOF
;;
  esac
  printf '%s  ✔ 协议教程：%s%s\n' "$G" "$f" "$O" >&2
}

proto_gocq(){
  local dir="$HOME/go-cqhttp" qq pass cfg
  [ -d "$dir" ] || { warn "还没装 go-cqhttp，回主菜单选第 8 项"; return 1; }
  qq=$(ask "机器人 QQ 号" "机器人 QQ 号（纯数字）：")
  printf '%s' "$qq" | grep -Eq '^[0-9]{5,12}$' || { warn "QQ 号格式不对"; return 1; }
  pass=$(ask "密码（可留空）" "QQ 密码，留空则启动后扫码登录：")
  cfg="$dir/config.yml"
  if [ -f "$cfg" ] && ! confirm "覆盖配置" "$cfg 已存在，会覆盖成新的，继续？"; then return 0; fi
  if [ "$DRYRUN" = 1 ]; then
    printf '%s  [模拟] 写 %s，反向连 ws://127.0.0.1:%s%s%s\n' "$D" "$cfg" "$PROTO_API_PORT" "$PROTO_API_PATH" "$O" >&2
  else
    cat > "$cfg" <<EOF
account:
  uin: $qq
  password: "$pass"
  encrypt: false
  status: 0
message:
  post-format: array
output:
  log-level: warn
  debug: false
database:
  leveldb:
    enable: true
servers:
  - ws-reverse:
      universal: ws://127.0.0.1:$PROTO_API_PORT$PROTO_API_PATH
      reconnect-interval: 3000
EOF
    ok "已写 $cfg"
  fi
  proto_guide gocq
  msg "下一步" "1) 先把 Bot 起起来（TRSS-Yunzai → 前台启动）\n2) 再 cd ~/go-cqhttp && ./go-cqhttp\n3) 扫码登录\n\n教程：$BASE/协议端-gocq-教程.txt"
}

proto_lagrange(){
  local dir="$HOME/Lagrange" f
  [ -d "$dir" ] || { warn "还没装 Lagrange，回主菜单选第 9 项"; return 1; }
  f="$dir/appsettings.json"
  if [ -f "$f" ] && ! confirm "覆盖配置" "$f 已存在，会覆盖，继续？"; then return 0; fi
  if [ "$DRYRUN" = 1 ]; then
    printf '%s  [模拟] 写 %s%s\n' "$D" "$f" "$O" >&2
  else
    cat > "$f" <<EOF
{
  "Logging": { "LogLevel": { "Default": "Information" } },
  "Account": { "Uin": 0, "Password": "", "Protocol": "Linux" },
  "QrCode": { "Console": true, "Linux": false },
  "Message": { "UseUnixTime": true },
  "SignServerUrl": "",
  "SignProxyUrl": "",
  "MusicSignServerUrl": "",
  "Implementations": [
    {
      "Type": "ReverseWebSocket",
      "Host": "127.0.0.1",
      "Port": $PROTO_API_PORT,
      "Suffix": "$PROTO_API_PATH",
      "ReconnectInterval": 5000,
      "HeartBeatInterval": 5000,
      "AccessToken": ""
    }
  ]
}
EOF
    ok "已写 $f"
  fi
  proto_guide lagrange
  msg "注意" "它依赖 glibc，纯 Termux 会报 not found。\n需要进 proot 容器运行，配置已经指向 ws://127.0.0.1:$PROTO_API_PORT$PROTO_API_PATH"
}

proto_botcfg(){   # $1=milky|satori  $2=端口
  local key="$1" port="$2" hb cf df
  hb=$(proto_host) || { warn "没检测到 Yunzai 系 Bot，先装一个再来"; return 1; }
  cf="$HOME/$hb/config/config/$key.yaml"
  df="$HOME/$hb/config/default_config/$key.yaml"
  if [ ! -f "$cf" ]; then
    [ -f "$df" ] || { warn "找不到模板 $df（Bot 版本太旧？）"; return 1; }
    [ "$DRYRUN" = 1 ] || { mkdir -p "$(dirname "$cf")"; cp "$df" "$cf"; }
    ok "从模板生成 $cf"
  fi
  yaml_set "$cf" enable true
  case "$key" in
    milky)  yaml_set "$cf" host 127.0.0.1; yaml_set "$cf" port "$port" ;;
    satori) yaml_set "$cf" http_endpoint "http://127.0.0.1:$port/satori/v1"
            yaml_set "$cf" ws_endpoint "ws://127.0.0.1:$port/satori/v1/events" ;;
  esac
  ok "已写入 $cf（enable: true，端口 $port）"
  proto_guide "$key"
  msg "下一步" "改完配置要重启 Bot 才生效。\n文件：$cf"
}

proto_check(){
  cls
  printf '\n%s协议链路自检%s\n\n' "$C" "$O"
  local hb code
  hb=$(proto_host) || hb="（未装 Bot）"
  printf '  Bot 目录 ：%s\n' "$hb"
  code=$(curl -s -o /dev/null -m 3 -w '%{http_code}' "http://127.0.0.1:$PROTO_API_PORT$PROTO_API_PATH" 2>/dev/null)
  if [ -n "$code" ] && [ "$code" != "000" ]; then
    printf '  Bot 端口 ：%s✔ %s 在监听（HTTP %s）%s\n' "$G" "$PROTO_API_PORT" "$code" "$O"
  else
    printf '  Bot 端口 ：%s✘ %s 无响应，Bot 没起或端口被改%s\n' "$R" "$PROTO_API_PORT" "$O"
  fi
  if pgrep -f "go-cqhttp" >/dev/null 2>&1; then
    printf '  go-cqhttp：%s✔ 在运行%s\n' "$G" "$O"
  else
    printf '  go-cqhttp：%s- 未运行（用不到可忽略）%s\n' "$D" "$O"
  fi
  [ -f "$HOME/go-cqhttp/config.yml" ] && printf '  反向地址 ：ws://127.0.0.1:%s%s\n' "$PROTO_API_PORT" "$PROTO_API_PATH"
  [ -f "$HOME/Lagrange/appsettings.json" ] && printf '  Lagrange ：配置已生成（需 proot 运行）\n'
  printf '\n%s  按回车返回%s' "$Y" "$O"; read -r _
}

proto_menu(){
  local act
  while true; do
    act=$(menu "协议端管理" "让 Bot 接上 QQ / 微信 / 多平台\n\nBot 侧接入点：ws://127.0.0.1:$PROTO_API_PORT$PROTO_API_PATH" "${PROTO_ITEMS[@]}" 8 "链路自检" 0 "返回") || return
    case "$act" in
      0|"") return ;;
      1) proto_gocq ;;
      2) proto_lagrange ;;
      3) proto_guide napcat; msg "NapCat" "手机端装不了，原因和替代方案都在教程里：\n$BASE/协议端-napcat-教程.txt" ;;
      4) proto_botcfg milky 3000 ;;
      5) proto_botcfg satori 5140 ;;
      6) proto_guide comwechat; msg "微信" "手机端不支持，教程里给了替路：\n$BASE/协议端-comwechat-教程.txt" ;;
      7) proto_guide stdin; msg "stdin" "零配置调试，教程：\n$BASE/协议端-stdin-教程.txt" ;;
      8) proto_check ;;
      *) warn "没有这个编号"; sleep 1 ;;
    esac
  done
}

#------------------------------------------------------------
#  环境自检
#------------------------------------------------------------
do_check(){
  cls
  printf '\n%s环境自检%s\n\n' "$C" "$O"
  printf '  界面模式 ：%s\n' "纯文本"
  printf '  系统     ：%s\n' "$OSNAME"
  printf '  架构     ：%s（%s）\n' "$ARCH_RAW" "$ARCH"
  printf '  包管理器 ：%s\n' "${PKG:-无}"
  printf '  提权     ：%s\n' "${SUDO:-不需要}"
  printf '  服务管理 ：%s\n' "${SERVICE:-无（用 tmux / nohup）}"
  printf '  命令目录 ：%s\n' "$CMDPATH"
  printf '  终端尺寸 ：%s\n' "$(stty size 2>/dev/null || echo 读取失败)"
  printf '  node     ：%s\n' "$(node -v 2>/dev/null || echo 未安装)"
  printf '  npm      ：%s\n' "$(npm -v 2>/dev/null || echo 未安装)"
  printf '  pnpm     ：%s\n' "$(pnpm -v 2>/dev/null || echo 未安装)"
  printf '  git      ：%s\n' "$(git --version 2>/dev/null | awk '{print $3}' || echo 未安装)"
  printf '  python   ：%s\n' "$(python -V 2>&1 || echo 未安装)"
  printf '  磁盘可用 ：%s\n' "$(df -h "$HOME" 2>/dev/null | awk 'NR==2{print $4}')"
  printf '  日志     ：%s\n' "$LOG"
  printf '\n%s  按回车返回%s' "$Y" "$O"; read -r _
}

#------------------------------------------------------------
#  列表
#------------------------------------------------------------
do_list(){
  printf '\n%s%s v%s%s\n\n' "$C" "$NAME" "$VERSION" "$O"
  local l id nm kd dr nt mark
  for l in "${BOTS[@]}"; do
    id=$(f "$l" 1); nm=$(f "$l" 2); kd=$(f "$l" 3); dr=$(f "$l" 4); nt=$(f "$l" 7)
    mark=""; [ -d "$HOME/$dr" ] && mark="${G}[已安装]${O}"
    printf '%s%s%s) %s%s%s   %s(%s / ~%s)%s\n' "$G" "$id" "$O" "$C" "$nm" "$O" "$D" "$kd" "$dr" "$O"
    printf '     %s%s\n\n' "$nt" ""
    [ -n "$mark" ] && printf '     %s\n' "$mark"
  done
}

#------------------------------------------------------------
#  检查清单里的地址是否还活着
#------------------------------------------------------------
do_verify(){
  load_manifest
  printf '\n清单来源：%s\n\n' "$MANIFEST_SRC"
  local l nm u code
  for l in "${BOTS[@]}"; do
    nm=$(f "$l" 2)
    u=$(f "$l" 5); [ -z "$u" ] && u=$(f "$l" 6)
    u=${u%%;*}
    code=$(curl -sIL -o /dev/null -m 12 -w '%{http_code}' "$u" 2>/dev/null)
    case "$code" in
      200|301|302) printf '  %s✔%s %-16s %s\n' "$G" "$O" "$nm" "$u" ;;
      *)           printf '  %s’%s %-16s %s\n' "$R" "$O" "$nm" "${code:-无响应} $u" ;;
    esac
  done
  printf '\n'
}

#------------------------------------------------------------
#  主程序
#------------------------------------------------------------
case "${1:-}" in
  --list|-l) load_manifest; do_list; exit 0 ;;
  --verify|--checkurl) do_verify; exit 0 ;;
  --self-update)
    persist_self
    url="https://raw.githubusercontent.com/huazhao698/bot-installer/main/bot-install.sh"
    printf '从 %s 获取新版…\n' "$url"
    if curl -fsSL --connect-timeout 8 --max-time 30 -o "$BASE/installer.new" "$url" \
       && [ -s "$BASE/installer.new" ] && bash -n "$BASE/installer.new" 2>/dev/null; then
      mv -f "$BASE/installer.new" "$SELFCOPY"; chmod +x "$SELFCOPY"
      printf '已更新到 %s，重新运行 botm 生效\n' "$SELFCOPY"
    else
      printf '拉取失败或校验不通过，保持当前版本\n'
    fi
    exit 0 ;;
  --update|-u) load_manifest; printf '清单已更新：%s（%s 项）\n' "$MANIFEST_SRC" "${#BOTS[@]}"; exit 0 ;;
  --check|-c) do_check; exit 0 ;;
  --version|-v) echo "$NAME v$VERSION ($BUILD)"; exit 0 ;;
  --help|-h)
    do_list
    printf '用法：\n  bash %s            进入菜单\n' "$(basename "$0")"
    printf '  bash %s --list     查看支持列表\n' "$(basename "$0")"
    printf '  bash %s --check    环境自检\n' "$(basename "$0")"
    printf '  DRYRUN=1 bash %s   只打印命令，不真的执行\n\n' "$(basename "$0")"
    exit 0 ;;
esac

if [ "$OS" = unknown ]; then
  printf '%s暂不支持这台系统：%s / %s%s\n' "$R" "$(uname -s 2>/dev/null)" "$(uname -m 2>/dev/null)" "$O"
  printf '支持：Android(Termux/ZeroTermux)、Linux、macOS、Windows(MSYS2)、WSL\n'
  exit 1
fi

persist_self
say "启动 v$VERSION"
if [ "$PERSIST_SKIP" = 1 ]; then
  warn "当前是管道方式运行，无法自我备份"
  warn "想让它永久可留：curl -LO 下载后 bash 该文件，或手动 cp 到 ~/.bots/"
else
  if [ -f "$SELFCOPY" ]; then
    printf '%s  本体已备份：%s%s\n' "$D" "$SELFCOPY" "$O"
    mkdir -p "$CMDPATH" 2>/dev/null
    printf '#!/usr/bin/env bash\nexec bash "%s" "$@"\n' "$SELFCOPY" > "$CMDPATH/$CMDNAME" 2>/dev/null
    chmod +x "$CMDPATH/$CMDNAME" 2>/dev/null
  fi
fi
load_manifest
printf '%s  系统：%s · %s · 包管理 %s%s\n' "$D" "$OSNAME" "$ARCH" "${PKG:-无}" "$O"
printf '%s  清单来源：%s（%s 项）%s\n' "$D" "$MANIFEST_SRC" "${#BOTS[@]}" "$O"
[ "$DRYRUN" = 1 ] && warn "模拟模式：只打印命令，不会真的安装"

while true; do
  items=()
  for l in "${BOTS[@]}"; do
    id=$(f "$l" 1); nm=$(f "$l" 2); dr=$(f "$l" 4)
    mark=""; [ -d "$HOME/$dr" ] && mark="  [已安装]"
    items+=("$id" "$nm$mark")
  done
  items+=("p" "协议端管理（接 QQ / 多平台）")
  items+=("u" "刷新 Bot 清单")
  items+=("c" "环境自检")
  items+=("0" "退出")

  CHOOSE=$(menu "选择 Bot" "先选一个 Bot，装完再从同一菜单进入管理\n类型说明可直接看 --list" "${items[@]}") || exit 0
  [ -z "$CHOOSE" ] && continue

  case "$CHOOSE" in
    0) exit 0 ;;
    u|U) load_manifest; msg "清单" "来源：$MANIFEST_SRC\n条目：${#BOTS[@]} 个"; continue ;;
    p|P) proto_menu; continue ;;
    c|C) do_check; continue ;;
  esac

  hit=""
  for l in "${BOTS[@]}"; do
    [ "$(f "$l" 1)" = "$CHOOSE" ] && { hit="$l"; break; }
  done
  [ -z "$hit" ] && { warn "没有这个编号"; sleep 1; continue; }

  nm=$(f "$hit" 2); dr=$(f "$hit" 4); kd=$(f "$hit" 3)
  if [ -d "$HOME/$dr" ]; then
    if confirm "$nm" "检测到已安装（~/$dr）\n\ny → 进入管理菜单\n其它 → 重新安装"; then
      bot_menu "$nm" "$dr" "$kd"
    else
      do_install "$hit"
    fi
  else
    do_install "$hit"
  fi
done