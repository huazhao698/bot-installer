#!/usr/bin/env bash
#============================================================
#  Bot 安装管理器  v8.5.0  ·  全平台
#  Android(Termux/ZeroTermux) / Linux(Debian·Ubuntu·CentOS·Arch·Alpine·openSUSE)
#  macOS(brew) / Windows(MSYS2) / WSL  ·  Docker 内可用
#  多 Bot 安装 + 多端协议接入 + 服务器 systemd 守护
#  Bot 清单从 GitHub 实时拉取：huazhao698/bot-installer
#  用法：
#    hzab                              进入菜单（等同 bash bot-install.sh）
#    botm                              兼容别名（同一条命令）
#    bash bot-install.sh --install 8 --qq 123456
#                                      一条命令直接装（自动确认）
#    bash bot-install.sh --list        查看清单
#    bash bot-install.sh --check       环境自检
#    bash bot-install.sh --status      实时状态（进程/端口/日志），加 watch 每 2 秒刷新
#    bash bot-install.sh --logs 1      跟看某个 Bot 的实时输出（Ctrl+C 退出）
#    bash bot-install.sh --verify      检查清单里每个下载地址是否可用
#    bash bot-install.sh --update      刷新清单
#    bash bot-install.sh --uninstall 8 删除某个 Bot 的目录
#    bash bot-install.sh --self-update 更新脚本自身（比对 version 里的 md5，防半截文件）
#    bash bot-install.sh start 1        直接后台启动某个 Bot（stop/restart/log/health 同理）
#    DRYRUN=1 bash bot-install.sh      只打印将执行的命令
#  菜单里 p = 协议端管理：装 go-cqhttp / 配 Milky、Satori / 链路自检
#  装好后任意目录敲 hzab 即可回到这个菜单（启动/停止/看教程）
#============================================================
NAME="Bot 安装管理器"
VERSION="8.5.0"
BUILD="20261230a"
SELF="$(cd "$(dirname "$0")" 2>/dev/null && pwd)/$(basename "$0")"

# 安装目录 / 命令名 / 命令目录均可环境变量覆盖，多开并存时互不冲突：
#   BOTM_BASE=<目录>  BOTM_CMD_NAME=<命令名>  BOTM_CMD_PATH=<命令目录>
#   BOTM_CMD_ALIASES=<空格分隔别名>
BASE="${BOTM_BASE:-$HOME/.bots}"
LOG="$BASE/install.log"
CMDPATH="${BOTM_CMD_PATH:-${PREFIX:+$PREFIX/bin}}"
CMDNAME="${BOTM_CMD_NAME:-hzab}"
# 装完直接输主命令进菜单；botm 保留做兼容别名。
# 故意不占用 tsab / tsb —— 那是 TRSS 官方脚本的命令名，抢了会打架。
CMDALIASES="${BOTM_CMD_ALIASES:-$CMDNAME botm}"
GH_REPO="huazhao698/bot-installer"
DRYRUN="${DRYRUN:-0}"
# AUTO=1：非交互模式（--install 时），所有确认自动通过
AUTO="${BOTM_AUTO:-0}"
export PATH="$HOME/.local/bin:$PATH"
# 持久化设置文件（hzab config 读写）：镜像源 / 包源 / 崩溃自动重启 / 备份保留份数
SETTINGS="${BOTM_SETTINGS:-$BASE/settings.conf}"
CFG_GH_MIRROR="auto"
CFG_NPM_REGISTRY=""
CFG_PIP_INDEX=""
CFG_AUTO_RESTART="1"
CFG_KEEP_BACKUPS="5"

#------------------------------------------------------------
#  配色：256 色高亮（暗底终端按"提亮"取色），浅底终端自动换深色系
#  BOTM_THEME=dark|light 强制主题；BOTM_COLOR=1 强制上色
#  NO_COLOR / BOTM_NOCOLOR=1 / BOTM_PLAIN=1 / 管道运行 → 纯文本
#------------------------------------------------------------
BOTM_THEME="${BOTM_THEME:-}"
case "$BOTM_THEME" in
  dark|light) ;;
  *) case "${COLORFGBG##*;}" in
       ''|*[!0-9]*) BOTM_THEME=dark ;;
       *) if [ "${COLORFGBG##*;}" -ge 8 ] 2>/dev/null; then BOTM_THEME=light; else BOTM_THEME=dark; fi ;;
     esac ;;
esac
_ui_color=0
if [ -n "${NO_COLOR:-}" ] || [ "${BOTM_NOCOLOR:-0}" = 1 ] || [ "${BOTM_PLAIN:-0}" = 1 ]; then
  _ui_color=0
elif [ "${BOTM_COLOR:-0}" = 1 ] || [ -t 1 ] || [ -t 2 ]; then
  _ui_color=1
fi
_ui_256=0
case "${TERM:-}" in *256color*|screen*|tmux*|rxvt*|alacritty*|kitty*|foot*) _ui_256=1 ;; esac
_e=$'\033'
if [ "$_ui_color" = 0 ]; then
  C='' G='' Y='' R='' D='' P='' W='' BAR='' CHIP='' SELB=''
elif [ "$_ui_256" = 1 ]; then
  if [ "$BOTM_THEME" = light ]; then
    C="${_e}[1;38;5;25m";  G="${_e}[1;38;5;28m";  Y="${_e}[1;38;5;130m"; R="${_e}[1;38;5;160m"
    P="${_e}[1;38;5;91m";  D="${_e}[38;5;240m";   W="${_e}[1;38;5;232m"; BAR="${_e}[38;5;31m"
    CHIP="${_e}[48;5;152m${_e}[38;5;232m"; SELB="${_e}[48;5;111m"
  else
    C="${_e}[1;38;5;81m";  G="${_e}[1;38;5;114m"; Y="${_e}[1;38;5;222m"; R="${_e}[1;38;5;210m"
    P="${_e}[1;38;5;177m"; D="${_e}[38;5;245m";   W="${_e}[1;38;5;231m"; BAR="${_e}[38;5;67m"
    CHIP="${_e}[48;5;60m${_e}[1;38;5;231m"; SELB="${_e}[48;5;60m"
  fi
else
  C="${_e}[1;36m"; G="${_e}[1;32m"; Y="${_e}[1;33m"; R="${_e}[1;31m"
  P="${_e}[1;35m"; D="${_e}[2m";    W="${_e}[1;37m"; BAR="${_e}[36m"; CHIP="${_e}[7m"; SELB="${_e}[7m"
fi
O="${_e}[0m"
[ "$_ui_color" = 0 ] && O=''

mkdir -p "$BASE"

# 日志超过 5000 行就砍到最近 2000 行，避免长期使用后无限膨胀
# 展示用路径：把 $HOME 换成 ~，避免输出/截图里带出本机家目录
disp(){
  case "$1" in
    "$HOME"|"$HOME"/*) printf '~%s' "${1#"$HOME"}" ;;
    *) printf '%s' "$1" ;;
  esac
}

#------------------------------------------------------------
#  持久化设置：$BASE/settings.conf
#  gh_mirror / npm_registry / pip_index / auto_restart / keep_backups
#------------------------------------------------------------
load_settings(){
  CFG_GH_MIRROR="auto"; CFG_NPM_REGISTRY=""; CFG_PIP_INDEX=""; CFG_AUTO_RESTART="1"; CFG_KEEP_BACKUPS="5"
  [ -f "$SETTINGS" ] || return 0
  local k v
  while IFS='=' read -r k v || [ -n "$k" ]; do
    case "$k" in
      gh_mirror)
        case "$v" in
          auto|direct|ghproxy|mihomo|jsdelivr|gcore|fastly|http://*|https://*) CFG_GH_MIRROR="$v" ;;
        esac ;;
      npm_registry) case "$v" in ''|http://*|https://*) CFG_NPM_REGISTRY="$v" ;; esac ;;
      pip_index)    case "$v" in ''|http://*|https://*) CFG_PIP_INDEX="$v" ;; esac ;;
      auto_restart) case "$v" in 0|1) CFG_AUTO_RESTART="$v" ;; esac ;;
      keep_backups) case "$v" in [1-9]|[1-9][0-9]) CFG_KEEP_BACKUPS="$v" ;; esac ;;
    esac
  done < "$SETTINGS"
  return 0
}

settings_save(){
  mkdir -p "$BASE" 2>/dev/null
  {
    printf '# bot-installer 持久化设置（用 hzab config <键> <值> 修改）\n'
    printf 'gh_mirror=%s\n' "$CFG_GH_MIRROR"
    printf 'npm_registry=%s\n' "$CFG_NPM_REGISTRY"
    printf 'pip_index=%s\n' "$CFG_PIP_INDEX"
    printf 'auto_restart=%s\n' "$CFG_AUTO_RESTART"
    printf 'keep_backups=%s\n' "$CFG_KEEP_BACKUPS"
  } > "$SETTINGS"
}

# 镜像键 → 仓库内某个文件的完整地址（自定义键按模板替换 __P__）
gh_mirror_url(){
  local k="$1" p="$2" t
  case "$k" in
    direct)   printf 'https://raw.githubusercontent.com/%s/main/%s' "$GH_REPO" "$p" ;;
    ghproxy)  printf 'https://gh-proxy.com/https://raw.githubusercontent.com/%s/main/%s' "$GH_REPO" "$p" ;;
    mihomo)   printf 'https://ghproxy.mihomo.me/https://raw.githubusercontent.com/%s/main/%s' "$GH_REPO" "$p" ;;
    jsdelivr) printf 'https://cdn.jsdelivr.net/gh/%s@main/%s' "$GH_REPO" "$p" ;;
    gcore)    printf 'https://gcore.jsdelivr.net/gh/%s@main/%s' "$GH_REPO" "$p" ;;
    fastly)   printf 'https://fastly.jsdelivr.net/gh/%s@main/%s' "$GH_REPO" "$p" ;;
    *)        t="$k"; printf '%s' "${t//__P__/$p}" ;;
  esac
}

mirror_label(){
  case "$1" in
    auto)     printf '自动（直连→gh-proxy→mihomo→jsDelivr 依次回退）' ;;
    direct)   printf '直连 raw.githubusercontent.com' ;;
    ghproxy)  printf 'gh-proxy.com 优先' ;;
    mihomo)   printf 'ghproxy.mihomo.me 优先' ;;
    jsdelivr) printf 'jsDelivr cdn 优先' ;;
    gcore)    printf 'jsDelivr gcore 优先' ;;
    fastly)   printf 'jsDelivr fastly 优先' ;;
    *)        printf '自定义：%s' "$1" ;;
  esac
}

load_settings

trim_log(){
  [ -f "$LOG" ] || return 0
  local n
  n=$(wc -l < "$LOG" 2>/dev/null || echo 0)
  [ "${n:-0}" -gt 5000 ] 2>/dev/null || return 0
  tail -n 2000 "$LOG" > "$LOG.tmp" 2>/dev/null && mv -f "$LOG.tmp" "$LOG" 2>/dev/null
}
trim_log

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
  # 原子替换：别直接覆盖正在被别的 hzab 执行的同一文件
  cat "$SELF" > "$SELFCOPY.tmp.$$" 2>/dev/null && chmod +x "$SELFCOPY.tmp.$$" 2>/dev/null \
    && mv -f "$SELFCOPY.tmp.$$" "$SELFCOPY" 2>/dev/null
}


#------------------------------------------------------------
#  实时运行基础：中断保护 / 断点续装 / 实时探测
#------------------------------------------------------------
STATE_DIR="$BASE/state"
INSTALL_CHILD=""
mkdir -p "$STATE_DIR" 2>/dev/null

# 断点续装：每个 Bot 记录“已完成哪几步”，断网、断电、切后台被杀之后重跑能接着来
ph_file(){ printf '%s/%s.done' "$STATE_DIR" "$1"; }
ph_ok(){ grep -qx -- "$2" "$(ph_file "$1")" 2>/dev/null; }
ph_add(){ mkdir -p "$STATE_DIR" 2>/dev/null; ph_ok "$1" "$2" || printf '%s\n' "$2" >> "$(ph_file "$1")"; }
ph_run(){ mkdir -p "$STATE_DIR" 2>/dev/null; printf '%s %s\n' "$2" "$(date +%s)" > "$STATE_DIR/$1.run"; }
ph_end(){ rm -f "$STATE_DIR/$1.run" 2>/dev/null; }
ph_clear(){ rm -f "$STATE_DIR/$1.done" "$STATE_DIR/$1.run" 2>/dev/null; }

# 单实例锁：Termux 里手抖连点两下、或两个窗口同时装，会把同一目录的依赖写坏
LOCK_HELD=0
lock_acquire(){
  local f="$BASE/.lock" old="" oldpid _cmd mine=0
  mkdir -p "$BASE" 2>/dev/null
  if [ -s "$f" ]; then
    old=$(head -n1 "$f" 2>/dev/null)
    oldpid="${old%%|*}"; oldpid="${oldpid//[!0-9]/}"
    if [ -n "$oldpid" ] && [ "$oldpid" != "$$" ] && kill -0 "$oldpid" 2>/dev/null; then
      # PID 可能被系统回收给别的进程：核对命令行确属本脚本，避免把别人的进程误判成占用
      _cmd=$(ps -o args= -p "$oldpid" 2>/dev/null)
      if [ -n "$_cmd" ]; then
        case " $_cmd " in *bot-install*|*installer.sh*|*"$CMDNAME"*|*botm*) mine=1 ;; esac
      fi
      if [ -z "$_cmd" ] || [ "$mine" = 1 ]; then
        printf '%s  ▲ 已经有一个 %s 在跑（PID %s）：可能是另一个窗口，或上一条命令还没退%s\n' "$Y" "$CMDNAME" "$oldpid" "$O" >&2
        printf '%s    等它跑完再操作；确实卡死了就 kill %s 后重试%s\n' "$D" "$oldpid" "$O" >&2
        return 1
      fi
      lograw "锁 PID $oldpid 命令行非本脚本，按陈旧锁覆盖"
    fi
  fi
  printf '%s|%s\n' "$$" "$(date +%s)" > "$f" 2>/dev/null
  LOCK_HELD=1
  return 0
}
lock_release(){ [ "$LOCK_HELD" = 1 ] && rm -f "$BASE/.lock" 2>/dev/null; LOCK_HELD=0; return 0; }
STEP_TMO=0

# 启动时提示“上次装到哪一步就断了”
resume_hint(){
  local f d ph ts
  [ -d "$STATE_DIR" ] || return 0
  for f in "$STATE_DIR"/*.run; do
    [ -f "$f" ] || continue
    d=${f##*/}; d=${d%.run}
    ph=""; ts=""
    read -r ph ts _ < "$f" 2>/dev/null || true
    [ -n "$ph" ] || continue
    warn "上次「$d」停在 $ph 这步（${ts:+$(date -d "@$ts" '+%m-%d %H:%M' 2>/dev/null || echo 时间未知)}），重跑会跳过已装好的部分"
  done
}

# 入口脚本每次运行都会把远端 version 落到 $BASE/version.remote。
# 这里只读本地文件（不联网、不拖慢启动）：远端比本机新才提示一句。
ver_hint(){
  local f="$BASE/version.remote" rv top
  [ -f "$f" ] || return 0
  rv=$(sed -n 's/^version=//p' "$f" 2>/dev/null | head -n1 | tr -d ' \r')
  [ -n "$rv" ] || return 0
  [ "$rv" = "$VERSION" ] && return 0
  # 远端可能反而更旧（CDN 缓存），只有它更新时才提示
  top=$(printf '%s\n%s\n' "$rv" "$VERSION" | sort -V 2>/dev/null | tail -n1)
  [ "$top" = "$rv" ] || return 0
  warn "远端已有 v$rv（本机 v$VERSION），想升级就运行：hzab --self-update"
}

# 递归收掉一个进程的所有子孙（管道里的 tee、子进程都要带走，否则会留孤儿占着网络）
_kill_tree(){
  local p="$1" c
  for c in $(pgrep -P "$p" 2>/dev/null); do _kill_tree "$c"; done
  kill -TERM "$p" 2>/dev/null
}

# Ctrl+C / kill 时收干净：停掉正在跑的子任务、删掉半截临时目录，并告诉用户能续装
_hzab_signal(){
  printf '\n'
  [ -n "$INSTALL_CHILD" ] && _kill_tree "$INSTALL_CHILD"
  for c in $(pgrep -P $$ 2>/dev/null); do _kill_tree "$c"; done
  rm -rf "$BASE"/.clone.* "$BASE"/.keep.* 2>/dev/null
  printf '%s  ▲ 已中断（%s）。已完成的步骤记住了，重新运行会从断点继续。%s\n' "$Y" "$1" "$O"
  printf '%s    日志：%s%s\n\n' "$D" "$(disp "$LOG")" "$O"
  exit 130
}
trap '_hzab_signal INT' INT
trap '_hzab_signal TERM' TERM
# Termux 切到后台会发 HUP：别让它把正在跑的安装打断
trap '' HUP
# 任何退出路径（正常/中断/报错）都放掉单实例锁，避免留下"假占用"
trap 'lock_release' EXIT

# 端口是否有人监听（优先 ss，没有就 bash 自带 /dev/tcp，不依赖 netstat）
port_open(){
  local p="$1"
  if command -v ss >/dev/null 2>&1; then
    [ -n "$(ss -lnt 2>/dev/null | awk -v p=":$p" '$4 ~ p"$" {print $4; exit}')" ] && return 0
  fi
  (exec 3<>"/dev/tcp/127.0.0.1/$p") 2>/dev/null && { exec 3>&- 2>/dev/null; return 0; }
  return 1
}

# Termux 基础包没有 ss（iproute2）也没有 lsof：直接读 /proc/net/tcp(.6) 找监听套接字的 inode，
# 再到 /proc/<pid>/fd 里按 socket:[inode] 反查是哪个进程在听（Android 上 /proc 可读，实测可用）
pid_by_port_proc(){
  local port="$1" hex ino pid
  [ -r /proc/net/tcp ] || return 1
  hex=$(printf '%04X' "$port")
  # state 0A = LISTEN；local_address 形如 0100007F:09E8，末 4 位是端口
  for ino in $(awk -v h=":$hex" 'NR>1 && $4=="0A" && toupper(substr($2,length($2)-4))==h {print $10}' \
                 /proc/net/tcp /proc/net/tcp6 2>/dev/null); do
    [ -n "$ino" ] || continue
    pid=$(ls -l /proc/[0-9]*/fd/* 2>/dev/null | awk -v s="socket:[$ino]" '$NF==s {print $9; exit}' \
            | sed -n 's|^/proc/\([0-9][0-9]*\)/fd/.*|\1|p')
    [ -n "$pid" ] && { printf '%s' "$pid"; return 0; }
  done
  return 1
}

# 某个 Bot 目录的进程号（run.sh 包装脚本会一直在，node 换了也能找到）
# 从"谁在监听这个端口"反查 PID：run.sh 里 exec 换掉进程名、又没有 pid 文件时的兜底
pid_by_port(){
  local port="$1" p=""
  if command -v ss >/dev/null 2>&1; then
    p=$(ss -lptnH "sport = :$port" 2>/dev/null | sed -n 's/.*pid=\([0-9][0-9]*\).*/\1/p' | head -n1)
  fi
  if [ -z "$p" ] && command -v lsof >/dev/null 2>&1; then
    p=$(lsof -tiTCP:"$port" -sTCP:LISTEN 2>/dev/null | head -n1)
  fi
  # 两者都没有（Termux 默认就是这种）：退回 /proc 反查
  if [ -z "$p" ]; then
    p=$(pid_by_port_proc "$port" 2>/dev/null) || p=""
  fi
  printf '%s' "$p"
}

# 这个 PID 是不是真在这个 Bot 目录里跑：看 cwd，再看命令行里有没有目录路径
pid_in_dir(){
  local p="$1" dr="$2" want cwd cmd
  want=$(readlink -f "$HOME/$dr" 2>/dev/null)
  [ -n "$want" ] || want="$HOME/$dr"
  cwd=$(readlink -f "/proc/$p/cwd" 2>/dev/null)
  [ -n "$cwd" ] && [ "$cwd" = "$want" ] && return 0
  cmd=$(tr '\0' ' ' < "/proc/$p/cmdline" 2>/dev/null)
  case "$cmd" in *"$want"*|*"$HOME/$dr"*) return 0 ;; esac
  return 1
}

# 这个 PID 是不是属于某个 Bot 目录（run.sh 里 exec 掉进程名后，只能靠 cwd 认）
pid_owned_by(){
  local pid="$1" dr="$2"
  [ -n "$pid" ] || return 1
  [ -n "$(readlink -f "$HOME/$dr" 2>/dev/null)" ] || return 1
  # 有 /proc（Linux/Termux）：必须 cwd 或命令行对得上才算，防 PID 复用把别人的进程当成这个 Bot
  if [ -d "/proc/$pid" ]; then
    pid_in_dir "$pid" "$dr"
    return $?
  fi
  # 没 /proc（macOS 等）只能信 run.sh 写下的 pid 文件
  [ -s "$HOME/$dr/.run.pid" ] && [ "$(head -n1 "$HOME/$dr/.run.pid" 2>/dev/null)" = "$pid" ] && return 0
  return 1
}

bot_pid(){
  local d="$HOME/$1" p=""
  # 1) run.sh 自己写的 pid 文件最可靠（exec 换进程名后按名字就找不到了）
  if [ -s "$d/.run.pid" ]; then
    p=$(head -n1 "$d/.run.pid" 2>/dev/null)
    if [ -n "$p" ] && kill -0 "$p" 2>/dev/null; then
      # 防 PID 复用/复制目录带来陈旧 pid 文件：能看 /proc 就核对这个 PID 是否真在本目录里跑
      if [ -d "/proc/$p" ] && ! pid_in_dir "$p" "$1"; then p=""; fi
    else p=""; fi
  fi
  # 2) 再按命令行找 run.sh
  [ -n "$p" ] || p=$(pgrep -f "$d/run.sh" 2>/dev/null | head -n1)
  # 3) run.sh 里 exec 掉了（比如直接 exec node），按目录路径兜底
  [ -n "$p" ] || p=$(pgrep -f "$d/" 2>/dev/null | head -n1)
  printf '%s' "$p"
}

# 这个目录的 Bot 是不是"外连型协议端"（清单里类型为 bin 的 go-cqhttp / Lagrange）：
# 它们自己不监听 2536，而是作为客户端反向去连 Bot 的 2536（ws-reverse）。
# 所以判活、启停、健康检查都不能拿 2536 端口当条件，否则会误杀正在监听 2536 的 Bot。
is_proto_bin(){
  local dr="$1" l
  case "$dr" in ''|*/*) return 1 ;; esac
  for l in "${BOTS[@]}"; do
    case "$l" in *'|'*) ;; *) continue ;; esac
    if [ "$(printf '%s' "$l" | cut -d'|' -f4)" = "$dr" ]; then
      [ "$(printf '%s' "$l" | cut -d'|' -f3)" = bin ]
      return $?
    fi
  done
  return 1
}

# 这个 Bot 自己在听的端口（按 PID 归属查，不把系统里别人的 8080 算进来）
bot_ports(){
  local d="$HOME/$1" pids ports=""
  pids=$(pgrep -f "$d" 2>/dev/null | paste -sd'|' - 2>/dev/null)
  if [ -n "$pids" ] && command -v ss >/dev/null 2>&1; then
    ports=$(ss -lntp 2>/dev/null | grep -E "pid=($pids)," | awk '{print $4}' \
            | sed 's/.*://' | sort -un | paste -sd',' - 2>/dev/null)
  fi
  # 协议端不监听 2536，不能把别的 Bot 的 2536 算成它的
  if [ -z "$ports" ] && ! is_proto_bin "$1" && port_open 2536; then ports="2536"; fi
  printf '%s' "$ports"
}

# 文件 md5（Termux 上是 md5sum，macOS 是 md5，两者都要认）
md5of(){
  if command -v md5sum >/dev/null 2>&1; then md5sum "$1" 2>/dev/null | cut -c1-32
  elif command -v md5 >/dev/null 2>&1; then md5 -q "$1" 2>/dev/null
  fi
}

# 取一个地址的 HTTP 状态码；不通返回 000，最多等 3 秒，绝不拖住主流程
http_status(){
  local u="$1" c=""
  command -v curl >/dev/null 2>&1 && c=$(curl -o /dev/null -sS -m 3 -w '%{http_code}' "$u" 2>/dev/null)
  printf '%s' "${c:-000}"
}

# 这个 Bot 到底活没活：端口在听 + /status 有 2xx 才算真的就绪
# 返回 0=健康 1=没起 2=端口在听但接口没响应 3=端口在听但接口报错
bot_health(){
  local dr="$1" port="${2:-2536}" code
  # 协议端（go-cqhttp / Lagrange）反向连 Bot 的 2536，自身不监听任何固定端口：
  # 只能看进程是否活着，不能拿端口说它"没起来"
  if is_proto_bin "$dr"; then
    if [ -n "$(bot_pid "$dr")" ]; then
      printf '协议端进程运行中（反向连 Bot 的 %s，自身不监听该端口）' "$port"; return 0
    fi
    printf '协议端进程未运行'; return 1
  fi
  port_open "$port" || { printf '端口 %s 未监听' "$port"; return 1; }
  code=$(http_status "http://127.0.0.1:$port/status")
  case "$code" in
    2*)  printf 'HTTP %s，接口正常' "$code"; return 0 ;;
    000) printf '端口 %s 在听，/status 无响应（可能还在加载或没扫码）' "$port"; return 2 ;;
    *)   printf '端口 %s 在听，/status 返回 %s' "$port" "$code"; return 3 ;;
  esac
}

# 按 编号 / 名称 / 目录名 找一行清单
resolve_bot(){
  local sel="$1" l
  for l in "${BOTS[@]}"; do
    if [ "$(f "$l" 1)" = "$sel" ] || [ "$(f "$l" 2)" = "$sel" ] || [ "$(f "$l" 4)" = "$sel" ]; then
      printf '%s' "$l"; return 0
    fi
  done
  return 1
}

# 停一个 Bot：先整棵树 TERM，6 秒不退再 KILL，最后确认确实没了
svc_stop(){
  local dr="$1" pid i _alive pb=0 _pp
  is_proto_bin "$dr" && pb=1
  pid=$(bot_pid "$dr")
  # 端口反查必须确认"2536 确实是这个目录的进程在听"才采信：
  # 否则 stop 一个没在跑的 Bot 时，会把正在听 2536 的另一个 Bot 当成本 Bot 杀掉。
  # 协议端（bin）不监听 2536，更不能用端口反查。
  if [ -z "$pid" ] && [ "$pb" = 0 ] && port_open "$PROTO_API_PORT"; then
    _pp=$(pid_by_port "$PROTO_API_PORT")
    pid_owned_by "$_pp" "$dr" && pid="$_pp"
  fi
  if [ -z "$pid" ]; then
    printf '%s  %s 本来就没在跑%s\n' "$D" "$dr" "$O" >&2
    return 1
  fi
  printf '%s  正在停止 %s（PID %s）…%s\n' "$D" "$dr" "$pid" "$O" >&2
  # 先落 .stop 标记，通知看门狗这次是人为停止，不要再把进程拉起来
  : > "$HOME/$dr/.stop" 2>/dev/null
  _kill_tree "$pid"
  for i in 1 2 3 4 5 6; do
    sleep 1
    _alive=$(bot_pid "$dr")
    if [ -z "$_alive" ] && [ "$pb" = 0 ] && port_open "$PROTO_API_PORT"; then _alive="port"; fi
    [ -z "$_alive" ] && break
    [ "$i" = 6 ] && pkill -KILL -f "$HOME/$dr/run.sh" 2>/dev/null
  done
  rm -f "$HOME/$dr/.run.pid" 2>/dev/null
  # 协议端停止后 2536 是 Bot 在听，与本目录无关：只确认进程没了即可
  if [ -z "$(bot_pid "$dr")" ] && { [ "$pb" = 1 ] || ! port_open "$PROTO_API_PORT"; }; then
    printf '%s  ✔ 已停止：%s%s\n' "$G" "$dr" "$O" >&2
    return 0
  fi
  printf '%s  ✘ 停不下来，手动执行：pkill -9 -f "%s"%s\n' "$R" "$HOME/$dr/run.sh" "$O" >&2
  return 1
}

# 后台起一个 Bot：setsid 脱离终端，输出追加到 ~/.bots/<dir>.out，起来后盯端口
SVC_NEW=0   # 本次 svc_start 是否真的新拉起了一个进程（1=新起，0=本来就在跑）
svc_start(){
  local dr="$1" pid _pv pb=0
  SVC_NEW=0
  [ -f "$HOME/$dr/run.sh" ] || { printf '%s  %s 没有 run.sh，先重新安装%s\n' "$R" "$dr" "$O" >&2; return 1; }
  is_proto_bin "$dr" && pb=1
  pid=$(bot_pid "$dr")
  if [ -z "$pid" ] && [ "$pb" = 0 ] && port_open "$PROTO_API_PORT"; then
    _pv=$(pid_by_port "$PROTO_API_PORT")
    pid_owned_by "$_pv" "$dr" && pid="$_pv"
  fi
  if [ -n "$pid" ]; then
    # 协议端（go-cqhttp / Lagrange）不监听 2536：进程在就是已在运行
    if [ "$pb" = 1 ]; then
      printf '%s  %s 已在运行（PID %s），不用重复启动%s\n' "$G" "$dr" "$pid" "$O" >&2
      return 0
    fi
    # 进程在 ≠ 能用：有的 Bot 卡死或崩在加载阶段，端口一直不通，直接说"已在运行"会误导
    if port_open "$PROTO_API_PORT"; then
      local _lp=""; _lp=$(pid_by_port "$PROTO_API_PORT")
      if [ -n "$_lp" ] && [ "$_lp" != "$pid" ] && ! pid_owned_by "$_lp" "$dr"; then
        warn "进程在（PID $pid），但端口 $PROTO_API_PORT 被别的程序（PID $_lp）占着，它没法接流量"
        warn "先 kill $_lp 再 $CMDNAME start"
        return 1
      fi
      printf '%s  %s 已在运行（PID %s），不用重复启动%s\n' "$G" "$dr" "$pid" "$O" >&2
      return 0
    fi
    say "进程在（PID $pid），但端口 $PROTO_API_PORT 还没通，等一会儿复核…"
    if await_up "$dr" 10 "$PROTO_API_PORT"; then return 0; fi
    warn "PID $pid 在跑但端口一直没通：多半卡住或已崩，试 $CMDNAME restart <编号>，再看 $CMDNAME log <编号>"
    return 1
  fi
  # 端口被别的程序占着时，装好也起不来——先把"谁占了"说清楚，别让它默默失败
  # 协议端不用 2536，跳过这段检查
  if [ "$pb" = 0 ] && port_open "$PROTO_API_PORT"; then
    local _occ _cmd _own=0 _i
    _occ=$(pid_by_port "$PROTO_API_PORT")
    _cmd=""
    [ -n "$_occ" ] && _cmd=$(ps -o args= -p "$_occ" 2>/dev/null | cut -c1-50)
    for _i in "${BOTS[@]}"; do
      pid_owned_by "$_occ" "$(f "$_i" 4)" && _own=1
    done
    printf '%s  ▲ 端口 %s 已被占用（PID %s%s）%s\n' "$Y" "$PROTO_API_PORT" "${_occ:-未知}" "${_cmd:+，$_cmd}" "$O" >&2
    if [ "$_own" = 1 ]; then
      printf '%s    看起来是别的 Bot 还开着：%s status 看谁在跑，先 stop 掉再启动本个%s\n' \
        "$D" "$CMDNAME" "$O" >&2
    else
      printf '%s    占用它的不是本脚本的 Bot，先 kill %s，或改端口后再启动%s\n' \
        "$D" "${_occ:-<PID>}" "$O" >&2
    fi
  fi
  mkdir -p "$BASE"
  # 上一轮日志留一份 .out.1，本次干净开写，状态页 LAST LINE 不会读到旧错误
  [ -s "$BASE/$dr.out" ] && mv -f "$BASE/$dr.out" "$BASE/$dr.out.1" 2>/dev/null
  svc_launch "$dr"
  SVC_NEW=1
  sleep 1
  await_up "$dr" 20 2536
}

# 后台脱离终端启动一个 Bot：优先 setsid（新会话，关终端/挂断都不断）；
# Termux 精简系统或没装 util-linux 时没有 setsid，退回 nohup + &，同样不受 SIGHUP 影响
svc_launch(){
  local dr="$1"
  rm -f "$HOME/$dr/.stop" 2>/dev/null
  if command -v setsid >/dev/null 2>&1; then
    # 整段整体后台化：父 shell 立刻返回，子进程换新会话继续跑，关终端也不受影响
    ( cd "$HOME/$dr" && exec setsid bash "$HOME/$dr/run.sh" \
        >>"$BASE/$dr.out" 2>&1 < /dev/null ) >/dev/null 2>&1 &
  else
    ( cd "$HOME/$dr" || exit 1
      nohup bash "$HOME/$dr/run.sh" >>"$BASE/$dr.out" 2>&1 < /dev/null &
    ) >/dev/null 2>&1 &
  fi
}

# 后台起来之后盯一会儿：进程在不在、端口通不通，实时报秒数
# 协议端（go-cqhttp / Lagrange）不监听 2536：改为"进程活着 + 连续稳定 3 秒"，刚起秒退立刻判失败
await_up(){
  local d="$1" lim="${2:-15}" port="${3:-2536}" t=0 pid _ownp seen=0
  if is_proto_bin "$d"; then
    while [ "$t" -lt "$lim" ]; do
      pid=$(bot_pid "$d")
      if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
        seen=$((seen+1))
        if [ "$seen" -ge 3 ]; then
          printf '%s  ✔ 已就绪：PID %s（协议端，%ss）%s\n' "$G" "$pid" "$t" "$O"
          printf '%s     它是反向去连 Bot 的 %s，自己不监听该端口；接没接上看 %s log %s%s\n' \
            "$D" "$port" "$CMDNAME" "$d" "$O"
          return 0
        fi
        if [ -t 2 ]; then
          printf '\r%s  … 协议端进程已起（PID %s），观察是否稳定 %ss/%ss%s   ' "$D" "$pid" "$t" "$lim" "$O"
        fi
      else
        if [ "$seen" -gt 0 ] || [ "$t" -ge 3 ]; then
          # 见过进程又消失了（或等了 3 秒还没出现）：秒退，不用把上限耗完
          printf '\n'
          warn "协议端进程没起来/已退出，最后 12 行输出："
          tail -n 12 "$BASE/$d.out" 2>/dev/null | sed 's/^/    /' >&2
          return 1
        fi
        if [ -t 2 ]; then
          printf '\r%s  … 等协议端进程出现 %ss/%ss%s   ' "$D" "$t" "$lim" "$O"
        fi
      fi
      sleep 1; t=$((t+1))
    done
    printf '\n'
    warn "协议端进程没起来，最后 12 行输出："
    tail -n 12 "$BASE/$d.out" 2>/dev/null | sed 's/^/    /' >&2
    return 1
  fi
  while [ "$t" -lt "$lim" ]; do
    pid=$(bot_pid "$d")
    if [ -z "$pid" ] && port_open "$port"; then
      # 端口在听不一定是"我们的 Bot"：可能是别的程序占着，本 Bot 其实没起来
      _ownp=$(pid_by_port "$port")
      pid_owned_by "$_ownp" "$d" && pid="$_ownp"
    fi
    if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
      if port_open "$port"; then
        # 端口在听必须是"我们的"，否则别的程序占着 2536 会被误判成启动成功
        local _lp=""; _lp=$(pid_by_port "$port")
        if [ -n "$_lp" ] && [ "$_lp" != "$pid" ] && ! pid_owned_by "$_lp" "$d"; then
          if [ -t 2 ]; then
            printf '\r%s  … 进程在（PID %s）但端口 %s 被别的程序占着（PID %s），等它释放 %ss/%ss%s   ' \
              "$Y" "$pid" "$port" "$_lp" "$t" "$lim" "$O"
          elif [ $((t % 5)) -eq 0 ]; then
            printf '%s  … 端口 %s 被别的程序（PID %s）占着，我们的进程 PID %s 还没接管 %ss/%ss%s\n' \
              "$Y" "$port" "$_lp" "$pid" "$t" "$lim" "$O"
          fi
          sleep 1; t=$((t+1)); continue
        fi
        local hx=""; hx=$(bot_health "$d" "$port" 2>/dev/null || true)
        printf '\r%s  ✔ 已就绪：PID %s，端口 %s 在听（%ss）%s\n' "$G" "$pid" "$port" "$t" "$O"
        [ -n "$hx" ] && printf '%s     %s%s\n' "$D" "$hx" "$O"
        return 0
      fi
      if [ -t 2 ]; then
        printf '\r%s  … 进程已起（PID %s），等端口 %s 就绪 %ss/%ss%s   ' "$D" "$pid" "$port" "$t" "$lim" "$O"
      elif [ $((t % 5)) -eq 0 ]; then
        printf '%s  … 进程已起（PID %s），等端口 %s 就绪 %ss/%ss%s\n' "$D" "$pid" "$port" "$t" "$lim" "$O"
      fi
    else
      if [ -t 2 ]; then
        printf '\r%s  … 等进程出现 %ss/%ss%s   ' "$D" "$t" "$lim" "$O"
      elif [ $((t % 5)) -eq 0 ]; then
        printf '%s  … 等进程出现 %ss/%ss%s\n' "$D" "$t" "$lim" "$O"
      fi
    fi
    sleep 1; t=$((t+1))
  done
  printf '\n'
  if port_open "$port" && ! pid_owned_by "$(pid_by_port "$port")" "$d"; then
    warn "端口 $port 被别的程序占着（PID $(pid_by_port "$port")），本 Bot 起不来；先停掉它再 start"
    return 1
  fi
  pid=$(bot_pid "$d")
  if [ -n "$pid" ]; then
    warn "进程在（PID $pid），但 $port 端口还没通；可能仍在加载，看日志确认"
  else
    warn "进程没起来，最后 12 行输出："
    tail -n 12 "$BASE/$d.out" 2>/dev/null | sed 's/^/    /' >&2
  fi
  return 1
}

# 并发测速：一次把所有候选地址测完，按实测速度从快到慢输出（不通的排最后）
order_urls(){
  [ "$#" -gt 0 ] || return 1
  local tmpd="$BASE/.probe" u i=0 f code sp
  rm -rf "$tmpd"; mkdir -p "$tmpd" 2>/dev/null || { printf '%s\n' "$@"; return 0; }
  for u in "$@"; do
    i=$((i+1))
    printf '%s' "$u" > "$tmpd/$i.url"
    ( r=$(curl -o /dev/null -sL -m 5 --connect-timeout 3 \
            -w '%{http_code} %{speed_download}' "$u" 2>/dev/null)
      printf '%s\n' "$r" > "$tmpd/$i.sp" ) &
  done
  wait
  for f in "$tmpd"/*.sp; do
    [ -f "$f" ] || continue
    i=${f##*/}; i=${i%.sp}
    code=""; sp=0
    read -r code sp < "$f" 2>/dev/null || true
    case "$code" in
      200|206) printf '%s %s\n' "${sp%%.*}" "$i" ;;
    esac
  done | sort -rn -k1 | while read -r sp i; do cat "$tmpd/$i.url"; printf '\n'; done
  i=0
  for u in "$@"; do
    i=$((i+1))
    code=""
    read -r code _ < "$tmpd/$i.sp" 2>/dev/null || true
    case "$code" in 200|206) ;; *) printf '%s\n' "$u" ;; esac
  done
  rm -rf "$tmpd"
}

# 剩余空间（MB）：优先 df -Pm（安卓 toybox 有），退化到 df -k
disk_free_mb(){
  local d="${1:-$HOME}" v
  v=$(df -Pm "$d" 2>/dev/null | awk 'NR==2{print $4}')
  case "$v" in ''|*[!0-9]*) v=$(df -Pk "$d" 2>/dev/null | awk 'NR==2{printf "%d", $4/1024}') ;; esac
  case "$v" in ''|*[!0-9]*) v=0 ;; esac
  printf '%s' "$v"
}

# 装之前先看空间：手机最坑的不是装不上，是装到 90% 写满卡死
disk_precheck(){
  local need="${1:-1500}" free
  free=$(disk_free_mb "$HOME")
  [ "$free" -gt 0 ] || return 0     # 拿不到就不拦
  if [ "$free" -lt 300 ]; then
    printf '\n%s  ✘ 空间只剩 %s MB，装不下去（node_modules 至少要 1 GB）%s\n' "$R" "$free" "$O"
    printf '%s    先清出空间再装：%s\n' "$D" "$O"
    printf '      Termux：pkg clean && rm -rf ~/.cache/pnpm ~/.npm\n'
    printf '      其它：du -sh ~/* | sort -h | tail -n 10\n\n'
    return 1
  fi
  if [ "$free" -lt "$need" ]; then
    warn "空间只剩 ${free} MB，建议先清到 1.5 GB 以上（依赖装一半写满会失败）"
  fi
  return 0
}

#------------------------------------------------------------
#  平台识别：Android / Linux / macOS / Windows-MSYS2 / WSL
#------------------------------------------------------------
OS=""; OSNAME=""; PKG=""; SUDO=""; SERVICE=""; ARCH=""; ARCH_RAW=""
# Android 上 dpkg 弹 conffile 询问会把整条命令卡死（用户真机踩过：N 敲进了 shell）
export DEBIAN_FRONTEND=noninteractive APT_LISTCHANGES_FRONTEND=none 2>/dev/null || true
detect_env(){
  local u id
  # BOTM_UNAME / BOTM_ARCH / BOTM_OSR 仅为自动化测试伪造平台保留
  u="${BOTM_UNAME:-$(uname -s 2>/dev/null || echo unknown)}"
  ARCH_RAW="${BOTM_ARCH:-$(uname -m 2>/dev/null || echo unknown)}"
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
        # shellcheck disable=SC1090  # 测试钩子会替换该路径，正常运行时固定读 /etc/os-release
        id=$(. "${BOTM_OSR:-/etc/os-release}" 2>/dev/null && echo "${ID:-} ${ID_LIKE:-}")
        case "$id" in
          *debian*|*ubuntu*|*kali*|*raspbian*|*deepin*) OS="debian" ;;
          *fedora*|*rhel*|*centos*|*rocky*|*alma*)      OS="redhat" ;;
          *arch*|*manjaro*|*endeavour*)                 OS="arch" ;;
          *alpine*)                                     OS="alpine" ;;
          *opensuse*|*suse*|*sles*)                       OS="suse" ;;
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
        if [ "${BOTM_WSL:-0}" = 1 ] || grep -qi microsoft /proc/version 2>/dev/null; then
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

  # 命令落地目录（BOTM_CMD_PATH 显式指定时不做自动判定）
  if [ -n "${BOTM_CMD_PATH:-}" ]; then
    CMDPATH="$BOTM_CMD_PATH"
  elif [ "$OS" = termux ]; then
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
    npm)
      case "$OS" in
        macos) echo node ;;
        msys)  echo "mingw-w64-x86_64-nodejs" ;;
        alpine) echo nodejs ;;
        *)     echo npm ;;
      esac ;;
    python)
      case "$OS" in
        termux|arch) echo python ;;
        macos)  echo python3 ;;
        msys)   echo "mingw-w64-x86_64-python" ;;
        *)      echo python3 ;;
      esac ;;
    venv)
      case "$OS" in
        debian) echo python3-venv ;;
        redhat) echo python3-devel ;;
        # Arch：venv 内置于 python 包，只需补 pip；包名 python-pip
        arch)   echo python-pip ;;
        msys)   echo "mingw-w64-x86_64-python" ;;
        *)      echo python3 ;;
      esac ;;
    go)
      case "$OS" in
        termux) echo golang ;;
        macos)  echo go ;;
        msys)   echo "mingw-w64-x86_64-go" ;;
        *)      echo go ;;
      esac ;;
    redis)
      case "$OS" in
        debian) echo redis-server ;;
        msys)   echo "mingw-w64-x86_64-redis" ;;
        *)      echo redis ;;
      esac ;;
    build)
      case "$OS" in
        debian) echo build-essential ;;
        redhat) echo "gcc gcc-c++ make" ;;
        arch)   echo base-devel ;;
        alpine) echo build-base ;;
        suse)   echo "gcc gcc-c++ make" ;;
        termux) echo "clang make" ;;
        *)      echo "" ;;
      esac ;;
    *)
      echo "$g" ;;
  esac
}

#  Termux 自举重建 / 手动换过源之后，官方源常常连不上，这里自动切国内镜像
#  只在 pkg update 失败时调用，原 sources.list 会备份一份
TERMUX_MIRRORS="https://mirrors.tuna.tsinghua.edu.cn/termux https://mirrors.ustc.edu.cn/termux https://mirrors.bfsu.edu.cn/termux"

# 只把 termux-main 这一行换成指定镜像，root-repo / x11-repo 等原样保留
termux_repo_apply(){
  local base="$1" f="${PREFIX:-}/etc/apt/sources.list" rest="$HOME/.bots/sources.keep"
  [ -n "${PREFIX:-}" ] && [ -f "$f" ] || return 1
  grep -v 'termux-main' "$f" >"$rest" 2>/dev/null || : >"$rest"
  { cat "$rest"; printf 'deb %s/apt/termux-main stable main\n' "$base"; } > "$f"
}

# 测一个源的下载速度（字节/秒），拿不到就返回 0
termux_mirror_speed(){
  local base="$1" sp
  sp=$(curl -o /dev/null -sL -m 6 --connect-timeout 4 \
        -w '%{speed_download}' "$base/apt/termux-main/dists/stable/Release" 2>/dev/null)
  case "$sp" in ''|*[!0-9.]*) echo 0 ;; *) echo "${sp%%.*}" ;; esac
}

# 当前 sources.list 里 termux-main 指向哪个源
termux_repo_current(){
  local f="${PREFIX:-}/etc/apt/sources.list"
  [ -f "$f" ] || { echo ""; return; }
  sed -n 's|^deb[[:space:]]\+\([^ ]*\).*termux-main.*|\1|p' "$f" | head -n1
}

# 主动体检：官方源在国内常见"能连、很慢"，等到它报错才换源就晚了。
# 这里直接测速，最快的不是当前源就换过去（原文件备份，切完 pkg update 验证）
termux_repo_fast(){
  local cur best best_sp=0 m sp
  [ "$OS" = termux ] || return 0
  [ "$DRYRUN" = 1 ] && return 0
  [ "${BOTM_NOMIRROR:-0}" = 1 ] && return 0
  [ -n "${PREFIX:-}" ] || return 0
  cur=$(termux_repo_current)
  [ -n "$cur" ] || return 0
  # 三个镜像并发测，最多 6 秒出全部结果（串行要 18 秒，用户会以为卡住）
  local tmpd="$BASE/.mspeed" i=0 u2
  rm -rf "$tmpd"; mkdir -p "$tmpd" 2>/dev/null
  for m in $TERMUX_MIRRORS; do
    i=$((i+1))
    printf '%s' "$m" > "$tmpd/$i.url"
    ( termux_mirror_speed "$m" > "$tmpd/$i.sp" 2>/dev/null ) &
  done
  wait
  i=0
  for m in $TERMUX_MIRRORS; do
    i=$((i+1))
    sp=""
    read -r sp < "$tmpd/$i.sp" 2>/dev/null || true
    case "$sp" in ''|*[!0-9]*) sp=0 ;; esac
    u2=$(cat "$tmpd/$i.url" 2>/dev/null || echo "$m")
    [ "$sp" -gt "$best_sp" ] 2>/dev/null && { best="$u2"; best_sp="$sp"; }
  done
  rm -rf "$tmpd"
  [ -n "${best:-}" ] || return 0
  [ "$best_sp" -lt 20000 ] 2>/dev/null && return 0   # 镜像也慢，别折腾
  case "$cur" in "$best"*) return 0 ;; esac
  sp=$(termux_mirror_speed "$cur")
  # 当前源已经比镜像快（或相当）就不动它
  [ "$sp" -ge $((best_sp * 7 / 10)) ] 2>/dev/null && return 0
  warn "当前源只有 $((sp / 1024)) KB/s，${best#https://} 有 $((best_sp / 1024)) KB/s，自动换源"
  cp -f "$PREFIX/etc/apt/sources.list" "$PREFIX/etc/apt/sources.list.bak.hzab" 2>/dev/null || true
  termux_repo_apply "$best" || return 0
  if DEBIAN_FRONTEND=noninteractive pkg update -y -o Dpkg::Options::="--force-confold" >>"$LOG" 2>&1; then
    ok "已切到 ${best#https://}（原文件备份到 sources.list.bak.hzab）"
  else
    [ -f "$PREFIX/etc/apt/sources.list.bak.hzab" ] && cp -f "$PREFIX/etc/apt/sources.list.bak.hzab" "$PREFIX/etc/apt/sources.list"
    warn "新源校验失败，已还原原 sources.list"
  fi
  return 0
}

termux_repo_fix(){
  [ "$OS" = termux ] || return 1
  [ "$DRYRUN" = 1 ] && return 1
  [ -n "${PREFIX:-}" ] && [ -f "$PREFIX/etc/apt/sources.list" ] || return 1
  cp -f "$PREFIX/etc/apt/sources.list" "$PREFIX/etc/apt/sources.list.bak.hzab" 2>/dev/null || true
  warn "Termux 官方源装不上，改用国内镜像（原文件备份到 sources.list.bak.hzab）"
  local m
  for m in $TERMUX_MIRRORS; do
    termux_repo_apply "$m" || return 1
    if DEBIAN_FRONTEND=noninteractive pkg update -y -o Dpkg::Options::="--force-confold" >>"$LOG" 2>&1; then
      ok "已切到 ${m#https://}"
      return 0
    fi
  done
  [ -f "$PREFIX/etc/apt/sources.list.bak.hzab" ] && cp -f "$PREFIX/etc/apt/sources.list.bak.hzab" "$PREFIX/etc/apt/sources.list"
  warn "国内镜像也不通；请手动执行 termux-change-repo 选一个就近的源"
  return 1
}

pkg_update(){
  case "$PKG" in
    # Termux 的 pkg 底层是 apt：升级 bash / profile 这类包时会弹 conffile 交互框（Y/I/N/O/D/Z），
    # 手机键盘下很容易按错把安装打断，统一非交互 + 保留旧配置
    pkg)         DEBIAN_FRONTEND=noninteractive pkg update -y -o Dpkg::Options::="--force-confold" ;;
    # 加超时：网络/镜像不通时 apt 会卡很久，强制 IPv4 也能躲开典型的 IPv6 挂起
    apt|apt-get) $SUDO apt-get -o Acquire::ForceIPv4=true -o Acquire::http::Timeout=20 \
                   -o Acquire::https::Timeout=20 -o Acquire::Retries=1 update -y ;;
    apk)         $SUDO apk update ;;
    pacman)      $SUDO pacman -Sy --noconfirm ;;
    dnf)         $SUDO dnf --setopt=timeout=20 --setopt=retries=1 makecache -y ;;
    yum)         $SUDO yum --setopt=timeout=20 --setopt=retries=1 makecache -y ;;
    zypper)      $SUDO zypper --non-interactive refresh ;;
    brew)        brew update ;;
    *)           return 1 ;;
  esac
}

pkg_install(){
  local -a names=(); local n p w
  for n in "$@"; do
    p=$(pkgname "$n")
    [ -n "$p" ] || continue
    # build 之类的复合项拆成多个包名
    for w in $p; do names+=("$w"); done
  done
  [ "${#names[@]}" -gt 0 ] || return 1
  case "$PKG" in
    pkg)     #  dpkg 遇到改过的 bash.bashrc / profile 会弹 conffile 交互框，-y 管不到它
             DEBIAN_FRONTEND=noninteractive pkg install -y -o Dpkg::Options::="--force-confold" "${names[@]}" \
               || pkg install -y "${names[@]}" ;;
    pacman)  $SUDO pacman -S --noconfirm --needed "${names[@]}" ;;
    apk)     $SUDO apk add "${names[@]}" ;;
    apt|apt-get) $SUDO env DEBIAN_FRONTEND=noninteractive $PKG -o Acquire::ForceIPv4=true \
                   -o Acquire::http::Timeout=20 -o Acquire::https::Timeout=20 \
                   -o Dpkg::Options::="--force-confold" install -y "${names[@]}" ;;
    dnf|yum)     $SUDO $PKG --setopt=timeout=20 --setopt=retries=1 install -y "${names[@]}" ;;
    zypper)      $SUDO $PKG install -y "${names[@]}" ;;
    brew)    brew install "${names[@]}" ;;
    *)       return 2 ;;
  esac
}

#  环境预检：开机先看基础工具在不在，缺的当场装好，别等选完 Bot 才失败
# 启动前轻量探一次下载源：全不通就提前把话讲清楚（只提示不阻断，仍可用本地缓存/内置清单）
preflight_net(){
  [ "$DRYRUN" = 1 ] && return 0
  command -v curl >/dev/null 2>&1 || return 0
  local u code
  for u in "${MANIFEST_URLS[@]}"; do
    code=$(curl -sIL -o /dev/null -m 4 --connect-timeout 3 -w '%{http_code}' "$u" 2>/dev/null)
    case "$code" in 2*|3*) return 0 ;; esac
  done
  warn "全部下载源暂时连不上（清单 / 代码 / 依赖都要联网）"
  warn "先确认网络或代理可用、能否访问 GitHub；手机端可换一条 jsDelivr 入口命令重跑"
  lograw "preflight_net: all manifest sources unreachable"
}

preflight(){
  local t still=() miss=()
  [ "$DRYRUN" = 1 ] && return 0
  # 国内网络下 Termux 官方源常见"能连、几 KB/s"，先把源换快，后面每一步都不再干等
  termux_repo_fast
  # Termux 切后台/锁屏会掐掉下载，申请唤醒锁就不打断了
  if [ "$OS" = termux ]; then
    if command -v termux-wake-lock >/dev/null 2>&1; then
      termux-wake-lock 2>/dev/null && ok "已拿唤醒锁（切后台 / 锁屏也不会断下载）"
    else
      warn "没找到 termux-wake-lock（pkg install -y termux-tools），切后台可能被系统掐断下载"
    fi
  fi
  for t in curl git; do
    command -v "$t" >/dev/null 2>&1 || miss+=("$t")
  done
  if [ "${#miss[@]}" -ne 0 ]; then
    printf '%s  环境预检：缺 %s，正在自动安装…%s\n' "$Y" "${miss[*]}" "$O" >&2
    if [ -z "$PKG" ]; then
      warn "这台机器没有包管理器，请手动安装：${miss[*]}"
      return 1
    fi
    pkg_install "${miss[@]}" >>"$LOG" 2>&1 || true
    hash -r
    for t in "${miss[@]}"; do command -v "$t" >/dev/null 2>&1 || still+=("$t"); done
    if [ "${#still[@]}" -ne 0 ]; then
      warn "当前源装不上（${still[*]}），先更新索引再试"
      if ! pkg_update >>"$LOG" 2>&1; then
        termux_repo_fix || true
      fi
      pkg_install "${still[@]}" >>"$LOG" 2>&1 || true
      hash -r
      still=()
      for t in "${miss[@]}"; do command -v "$t" >/dev/null 2>&1 || still+=("$t"); done
    fi
    if [ "${#still[@]}" -ne 0 ]; then
      warn "仍缺：${still[*]}"
      [ "$OS" = termux ] && warn "Termux 建议先 termux-change-repo 换国内源，再重跑本脚本"
      return 1
    fi
    ok "已自动补齐：${miss[*]}"
  else
    ok "环境预检：curl / git 就绪"
  fi
  preflight_net
}

# 二进制资产按平台挑选：[linux-arm64]url;[linux-amd64]url;...
pick_binurl(){
  local spec="$1" item tag url plat plain=""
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
        case ",$tag," in
          *",$plat,"*) echo "$url"; unset IFS; return 0 ;;
          *",$OS,"*)   echo "$url"; unset IFS; return 0 ;;
        esac
        ;;
      *)
        plain="$item"   # 无标签的通用地址，只有在没有任何标签命中时才用
        ;;
    esac
  done
  unset IFS
  [ -n "$plain" ] && { echo "$plain"; return 0; }
  return 1   # 有标签但都对不上：明确失败，绝不乱装别的架构
}

detect_env

#------------------------------------------------------------
#  输出与日志
#------------------------------------------------------------
lograw(){ printf '%s\n' "$*" >> "$LOG"; }
say(){  local t; t=$(date +%H:%M:%S); printf '%s%s%s %s%s%s\n' "$D" "$t" "$O" "$W" "$*" "$O"; lograw "[$t] $*"; }
ok(){   printf '%s  ✔%s %s%s%s\n' "$G" "$O" "$W" "$*" "$O"; lograw "OK   $*"; }
warn(){ printf '%s  ▲%s %s%s%s\n' "$Y" "$O" "$Y" "$*" "$O"; lograw "WARN $*"; }
die(){  printf '\n%s  ✘%s %s%s%s\n\n%s    日志 %s%s\n\n' "$R" "$O" "$W" "$*" "$O" "$D" "$(disp "$LOG")" "$O"; lograw "FAIL $*"; exit 1; }
# 顶部标识块：左侧竖条 + 品牌行 + 环境行，没有右边框，中文/emoji 不会撑歪
banner(){
  local sub="${1:-$OSNAME · $ARCH · 包管理 ${PKG:-无}}"
  printf '\n%s▌%s %s%s%s  %s%s%s\n' "$BAR" "$O" "$W" "$NAME" "$O" "$P" "v$VERSION" "$O" >&2
  printf '%s▌%s %s%s%s\n' "$BAR" "$O" "$D" "$sub" "$O" >&2
  printf '%s▌%s\n' "$BAR" "$O" >&2
}
#  清屏：只在真终端做（重定向到文件时保持日志干净）
#  注意别把 stdout 重定向到 stderr，那样会把 clear 的输出一起吞掉
cls(){
  [ -t 2 ] || return 0
  # 输出必须走 stderr：菜单在 $( ) 里渲染，stdout 已被管道接管
  { clear 2>/dev/null || printf '\033[H\033[2J\033[3J'; } >&2
}

# macOS 的 sed -i 必须带备份后缀，GNU sed 不能带，这里统一判一次
if sed --version >/dev/null 2>&1; then SEDI=(sed -i); else SEDI=(sed -i ''); fi

#------------------------------------------------------------
#  菜单（界面走 stderr，答案走 stdout，避免被 $( ) 吞掉）
#------------------------------------------------------------
menu(){
  local title="$1" text="$2"; shift 2
  local k v seen_l=0
  cls
  banner
  printf '%s▌%s %s%s%s\n' "$BAR" "$O" "$P" "$title" "$O" >&2
  printf '%s▌%s\n' "$BAR" "$O" >&2
  [ -n "$text" ] && printf '%b\n' "$text" | sed 's/^/  /' >&2
  printf '\n' >&2
  while [ $# -gt 1 ]; do
    k="$1"; v="$2"; shift 2
    case "$k" in
      [0-9]|[0-9][0-9])
        case "$v" in
          *"|已装") printf '  %s%2s%s  %s%s%s  %s● 已装%s\n' "$C" "$k" "$O" "$W" "${v%|已装}" "$O" "$CHIP" "$O" >&2 ;;
          *)             printf '  %s%2s%s  %s%s%s\n' "$C" "$k" "$O" "$W" "$v" "$O" >&2 ;;
        esac ;;
      *)
        if [ "$seen_l" = 0 ]; then
          printf '\n  %s── 更多 ──%s\n' "$D" "$O" >&2; seen_l=1
        fi
        printf '  %s%2s%s  %s%s%s\n' "$P" "$k" "$O" "$D" "$v" "$O" >&2 ;;
    esac
  done
  printf '\n%s  输入编号回车（直接回车 = 0）%s ' "$Y" "$O" >&2
  local a; read -r a || return 1
  echo "${a:-0}"
}

#   Bot 选择页：带类型徽标、已装状态、列对齐（窄屏也能对齐）
#   参数：标题  已装数  id  名称|类型|目录|已装  ...
botpick(){
  local title="$1" ninst="$2" ntot="$3"; shift 3
  local k v name kind dir inst seen_l=0 tcol
  cls
  banner
  printf '%s▌%s %s%s%s\n' "$BAR" "$O" "$P" "$title" "$O" >&2
  printf '%s▌%s  %s已装 %s / %s%s\n' "$BAR" "$O" "$D" "$ninst" "$ntot" "$O" >&2
  printf '%s▌%s\n' "$BAR" "$O" >&2
  printf '  %s%2s  %-16s %-6s%s%s\n' "$D" "#" "NAME" "TYPE" "STATUS" "$O" >&2
  printf '  %s───────────────────────────────────%s\n' "$D" "$O" >&2
  while [ $# -gt 1 ]; do
    k="$1"; v="$2"; shift 2
    case "$k" in
      0) if [ "$seen_l" = 0 ]; then
           printf '\n  %s── 更多 ──%s\n' "$D" "$O" >&2; seen_l=1
         fi
         printf '  %s%2s%s  %s%s%s\n' "$P" "$k" "$O" "$D" "$v" "$O" >&2 ;;
      [0-9]|[0-9][0-9])
        IFS='|' read -r name kind dir inst <<EOF2
$v
EOF2
        case "$kind" in
          node)    tcol="$G" ;;
          py)      tcol="$Y" ;;
          go)      tcol="$C" ;;
          gobuild) tcol="$P" ;;
          bin)     tcol="$P" ;;
          *)       tcol="$D" ;;
        esac
        if [ "$inst" = 1 ]; then
          printf '  %s%2s%s  %s%-16s%s %s%-6s%s %s● 已装 %s\n' \
            "$C" "$k" "$O" "$W" "$name" "$O" "$tcol" "$kind" "$O" "$CHIP" "$O" >&2
        else
          printf '  %s%2s%s  %s%-16s%s %s%-6s%s %s—%s\n' \
            "$C" "$k" "$O" "$W" "$name" "$O" "$tcol" "$kind" "$O" "$D" "$O" >&2
        fi ;;
      *)
        if [ "$seen_l" = 0 ]; then
          printf '\n  %s── 更多 ──%s\n' "$D" "$O" >&2; seen_l=1
        fi
        printf '  %s%2s%s  %s%s%s\n' "$P" "$k" "$O" "$D" "$v" "$O" >&2 ;;
    esac
  done
  local cw
  cw=$(tput cols 2>/dev/null || echo 80)
  case "$cw" in ''|*[!0-9]*) cw=80 ;; esac
  if [ "$cw" -ge 60 ]; then
    printf '\n%s  类型：node 云崽系 · py Python · go Go · bin 预编译%s\n' "$D" "$O" >&2
  else
    printf '\n%s  类型说明看 l（清单）%s\n' "$D" "$O" >&2
  fi
  printf '%s  输入编号回车（直接回车 = 0）%s ' "$Y" "$O" >&2
  local a; read -r a || return 1
  echo "${a:-0}"
}

#------------------------------------------------------------
#  键盘选择（TRSS 风格）：↑↓ 移动、Enter 确认、数字直跳、q 退出
#  非终端（管道 / 重定向 / BOTM_PLAIN=1）自动退回编号输入
#------------------------------------------------------------
_sp(){
  local n="$1"
  [ "$n" -gt 0 ] 2>/dev/null || return 0
  printf '%*s' "$n" ''
}
_dash(){
  printf '%s' "$(printf '─%.0s' $(seq 1 "${1:-1}"))"
}
#  显示宽度：优先用 wc -L（能正确算中文），不支持时按字节估算
_uwide(){
  local s="$1" w bytes ascii
  w=$(printf '%s' "$s" | wc -L 2>/dev/null | tr -dc '0-9')
  if [ -n "$w" ]; then printf '%s' "$w"; return; fi
  bytes=$(printf '%s' "$s" | wc -c)
  ascii=$(printf '%s' "$s" | LC_ALL=C tr -d '\200-\377' | wc -c)
  printf '%s' $(( ascii + (bytes - ascii) / 3 * 2 ))
}

_PB_IDS=(); _PB_NAME=(); _PB_KIND=(); _PB_INST=()

#  显示宽度：纯 bash 算，不 fork（wc/tput 在 Android 上每次几十毫秒）
#  3 字节 UTF-8 汉字占 2 列，所以 width = 字符数 + (字节数 - 字符数) / 2
_cw(){
  local s="$1" n b old="${LC_ALL:-}"
  n=${#s}
  LC_ALL=C; b=${#s}; LC_ALL="$old"
  if [ "$n" = "$b" ]; then printf '%s' "$n"; else printf '%s' $(( n + (b - n) / 2 )); fi
}

_PB_IDS=(); _PB_NAME=(); _PB_KIND=(); _PB_INST=()
PB_IW=52; PB_DASH=''; PB_TOP=5

#  只重绘一行：光标定位后整行覆盖，不重画整屏（这是"流畅"的关键）
_pb_put(){
  local i="$1" sel="$2" id nm kd st tcol bg rs cur line plain w pad
  id="${_PB_IDS[$i]}"; nm="${_PB_NAME[$i]}"; kd="${_PB_KIND[$i]}"
  if [ "$sel" = 1 ]; then cur="▸"; bg="$SELB"; rs="$O$SELB"; else cur=" "; bg=""; rs="$O"; fi
  #  量宽度时用 ASCII 占位：'▸' 是 3 字节但只占 1 列，直接量会多算一格
  if [ "$kd" = "-" ]; then
    printf -v plain '%s%2s  %s' "x" "$id" "$nm"
    printf -v line  '%s%s%2s%s  %s%s%s' "$cur" "$P" "$id" "$rs" "$W" "$nm" "$rs"
  else
    case "$kd" in
      node)      tcol="$G" ;;
      py)        tcol="$Y" ;;
      go|gobuild) tcol="$C" ;;
      bin)       tcol="$P" ;;
      *)         tcol="$D" ;;
    esac
    if [ "${_PB_INST[$i]}" = 1 ]; then st="● 已装"; else st=""; fi
    printf -v plain '%s%2s  %-16s %-7s %s' "x" "$id" "$nm" "$kd" "$st"
    printf -v line  '%s%s%2s%s  %s%-16s%s %s%-7s%s %s' \
      "$cur" "$C" "$id" "$rs" "$W" "$nm" "$rs" "$tcol" "$kd" "$rs" "$st"
  fi
  w=$(_cw "$plain"); pad=$(( PB_IW - w )); [ "$pad" -lt 0 ] && pad=0
  printf '\033[%d;1H%s│%s%s%s%*s%s│%s' \
    $(( PB_TOP + i )) "$BAR" "$O" "$bg" "$line" "$pad" '' "$O" "$BAR" >&2
}

#  首次整屏：清屏 + 框线，只跑一次
_pb_frame(){
  local i t tw l r
  cls
  printf -v PB_DASH '%*s' "$PB_IW" ''
  PB_DASH="${PB_DASH// /─}"
  printf '%s╭%s╮%s\n' "$BAR" "$PB_DASH" "$O" >&2
  t="Bot 安装管理器 v$VERSION"; tw=$(_cw "$t")
  l=$(( (PB_IW - tw) / 2 )); [ "$l" -lt 1 ] && l=1; r=$(( PB_IW - tw - l )); [ "$r" -lt 0 ] && r=0
  printf '%s│%s%*s%s%s%s%*s%s│%s\n' "$BAR" "$O" "$l" '' "$W" "$t" "$O" "$r" '' "$BAR" "$O" >&2
  t="$OSNAME · 已装 ${PB_NINST:-0} / ${PB_NTOT:-0}"; tw=$(_cw "$t")
  l=$(( (PB_IW - tw) / 2 )); [ "$l" -lt 1 ] && l=1; r=$(( PB_IW - tw - l )); [ "$r" -lt 0 ] && r=0
  printf '%s│%s%*s%s%s%s%*s%s│%s\n' "$BAR" "$O" "$l" '' "$D" "$t" "$O" "$r" '' "$BAR" "$O" >&2
  printf '%s├%s┤%s\n' "$BAR" "$PB_DASH" "$O" >&2
  for i in "${!_PB_IDS[@]}"; do _pb_put "$i" 0; done
  local tail=$(( PB_TOP + ${#_PB_IDS[@]} ))
  printf '\033[%d;1H%s├%s┤%s\n' "$tail" "$BAR" "$PB_DASH" "$O" >&2
  t="↑↓ 选择    Enter 确认    数字直跳    q 退出"
  #  箭头 ↑↓ 是 3 字节但只占 1 列，量宽度前先换成 ASCII（两处都要换，别漏）
  _fbw(){
    local x="$1"; x="${x//↑/x}"; x="${x//↓/x}"; _cw "$x"
  }
  tw=$(_fbw "$t")
  if [ "$tw" -gt $(( PB_IW - 2 )) ]; then t="↑↓ 选  Enter 定  数字跳  q 退"; tw=$(_fbw "$t"); fi
  if [ "$tw" -gt $(( PB_IW - 2 )) ]; then t="↑↓ · Enter · q"; tw=$(_fbw "$t"); fi
  l=$(( (PB_IW - tw) / 2 )); [ "$l" -lt 1 ] && l=1; r=$(( PB_IW - tw - l )); [ "$r" -lt 0 ] && r=0
  printf '%s│%s%*s%s%s%s%*s%s│%s\n' "$BAR" "$O" "$l" '' "$D" "$t" "$O" "$r" '' "$BAR" "$O" >&2
  printf '%s╰%s╯%s\n' "$BAR" "$PB_DASH" "$O" >&2
}

_pick_tui(){
  PB_NINST="$1"; PB_NTOT="$2"; shift 2
  _PB_IDS=(); _PB_NAME=(); _PB_KIND=(); _PB_INST=()
  local k v n kd dr in
  while [ $# -gt 1 ]; do
    k="$1"; v="$2"; shift 2
    _PB_IDS+=("$k")
    case "$v" in
      *"|"*)
        IFS='|' read -r n kd dr in <<EOF3
$v
EOF3
        in="${in:-0}"
        _PB_NAME+=("$n"); _PB_KIND+=("$kd"); _PB_INST+=("$in") ;;
      *)
        _PB_NAME+=("$v"); _PB_KIND+=("-"); _PB_INST+=("-") ;;
    esac
  done
  local cw
  cw=$(tput cols 2>/dev/null || echo 80)
  case "$cw" in ''|*[!0-9]*) cw=80 ;; esac
  PB_IW=$(( cw - 4 ))
  [ "$PB_IW" -gt 52 ] && PB_IW=52
  [ "$PB_IW" -lt 40 ] && PB_IW=40
  local idx=0 cnt=${#_PB_IDS[@]} key k2 i prev
  _pb_frame
  _pb_put 0 1
  while :; do
    prev=$idx
    IFS= read -rsn1 key || return 1
    case "$key" in
      '') printf '%s\n' "${_PB_IDS[$idx]}"; return 0 ;;
      $'\x1b')
        IFS= read -rsn2 -t 1 k2 || k2=""
        case "$k2" in
          '[A'|'OA') idx=$(( (idx - 1 + cnt) % cnt )) ;;
          '[B'|'OB') idx=$(( (idx + 1) % cnt )) ;;
          '[H'|'OH') idx=0 ;;
          '[F'|'OF') idx=$(( cnt - 1 )) ;;
        esac ;;
      [0-9])
        for i in "${!_PB_IDS[@]}"; do
          [ "${_PB_IDS[$i]}" = "$key" ] && { idx="$i"; break; }
        done ;;
      k|K) idx=$(( (idx - 1 + cnt) % cnt )) ;;
      j|J) idx=$(( (idx + 1) % cnt )) ;;
      q|Q) return 1 ;;
      *)
        for i in "${!_PB_IDS[@]}"; do
          [ "${_PB_IDS[$i]}" = "$key" ] && { idx="$i"; break; }
        done ;;
    esac
    if [ "$idx" != "$prev" ]; then
      _pb_put "$prev" 0
      _pb_put "$idx" 1
    fi
  done
}

#  入口：终端里走键盘选择，其余情况退回编号输入
pick_bots(){
  local title="$1" ninst="$2" ntot="$3"; shift 3
  if [ "${BOTM_PLAIN:-0}" != 1 ] && [ -t 0 ] && [ -t 2 ]; then
    _pick_tui "$ninst" "$ntot" "$@"
  else
    botpick "$title" "$ninst" "$ntot" "$@"
  fi
}

msg(){
  printf '\n%s▌%s %s%s%s\n' "$BAR" "$O" "$P" "$1" "$O" >&2
  printf '%b\n' "$2" | sed 's/^/  /' >&2
  [ "$AUTO" = 1 ] && return 0
  printf '\n%s  按回车继续…%s' "$D" "$O" >&2
  read -r _
}

confirm(){
  local a
  printf '\n%s▌%s %s%s%s\n' "$BAR" "$O" "$W" "$1" "$O" >&2
  printf '%b\n' "$2" | sed 's/^/  /' >&2
  if [ "$AUTO" = 1 ]; then
    printf '\n%s  自动模式：已确认%s\n' "$D" "$O" >&2
    return 0
  fi
  printf '\n%s  继续请输 y，其它键跳过%s ' "$Y" "$O" >&2
  read -r a
  [ "$a" = "y" ] || [ "$a" = "Y" ]
}

ask(){
  local a
  printf '\n%s▸%s %b\n%s  输入后回车%s ' "$BAR" "$O" "$2" "$Y" "$O" >&2
  read -r a || return 1
  echo "$a"
}

#------------------------------------------------------------
#  执行封装：统一走日志，DRYRUN 下只打印
#------------------------------------------------------------
STEPI=0
step(){
  local t="$1"; shift
  local cmdstr t0 dt rc pid sz now stalls=0 timedout=0 limit="${BOTM_STEP_TIMEOUT:-0}"
  # STEP_TMO：本步骤默认上限（step_net/step_deps 会临时设上），BOTM_STEP_TIMEOUT 一旦显式给了就优先用它
  [ "$limit" -gt 0 ] 2>/dev/null || limit="${STEP_TMO:-0}"
  cmdstr=$(printf '%s ' "$@")
  STEPI=$((STEPI+1))
  printf '\n%s  ▶ %s%02d%s  %s%s%s\n' "$C" "$D" "$STEPI" "$O" "$W" "$t" "$O" >&2
  lograw "\$ $cmdstr"
  if [ "$DRYRUN" = 1 ]; then
    printf '%s       [模拟] %s%s\n' "$D" "$cmdstr" "$O" >&2
    return 0
  fi
  t0=$SECONDS
  # 后台跑 + 实时盯：有输出就直接给用户看，长时间没输出就报秒数，绝不“黑屏像卡死”
  ( "$@" 2>&1 | tee -a "$LOG"; exit "${PIPESTATUS[0]}" ) &
  pid=$!
  INSTALL_CHILD=$pid
  sz=$(wc -c <"$LOG" 2>/dev/null || echo 0)
  while kill -0 "$pid" 2>/dev/null; do
    sleep 1
    now=$(wc -c <"$LOG" 2>/dev/null || echo 0)
    if [ "$now" -gt "$sz" ]; then sz=$now; stalls=0; else stalls=$((stalls+1)); fi
    dt=$((SECONDS-t0))
    if [ $((stalls % 8)) -eq 0 ] && [ "$stalls" -gt 0 ]; then
      if [ "$stalls" -ge 45 ]; then
        printf '%s       … 已等 %ss 无新输出（Ctrl+C 可中止，细节见 %s）%s\n' "$Y" "$dt" "$(disp "$LOG")" "$O" >&2
      else
        printf '%s       … 已用 %ss%s\n' "$D" "$dt" "$O" >&2
      fi
    fi
    if [ "$limit" -gt 0 ] 2>/dev/null && [ "$dt" -ge "$limit" ]; then
      printf '%s       ✘ 超过 %ss 没完成，已中止（细节见 %s）%s\n' "$R" "$limit" "$(disp "$LOG")" "$O" >&2
      timedout=1
      _kill_tree "$pid"
      # TERM 后留 2 秒退出；不退就 KILL 整棵树（含挂起的子进程），避免留下僵尸占着端口/网络
      for _i in 1 2; do sleep 1; kill -0 "$pid" 2>/dev/null || break; done
      if kill -0 "$pid" 2>/dev/null; then
        for _c in $(pgrep -P "$pid" 2>/dev/null); do kill -KILL "$_c" 2>/dev/null; done
        kill -KILL "$pid" 2>/dev/null || true
      fi
      break
    fi
  done
  wait "$pid" 2>/dev/null
  rc=$?
  INSTALL_CHILD=""
  dt=$((SECONDS-t0))
  if [ "$timedout" = 1 ]; then return 124; fi
  if [ "$rc" = 0 ]; then printf '%s       ✔ %ss%s\n' "$D" "$dt" "$O" >&2
  else printf '%s       ✘ %ss（退出码 %s）%s\n' "$R" "$dt" "$rc" "$O" >&2; fi
  return "$rc"
}

# 网络类步骤：默认 15 分钟上限（手机弱网、npm 镜像慢都不至于被误杀；BOTM_NET_TIMEOUT 可改）
step_net(){
  local _o="${STEP_TMO:-0}" _l="${BOTM_NET_TIMEOUT:-900}" _rc=0
  STEP_TMO="$_l"; step "$@" || _rc=$?
  STEP_TMO="$_o"; return "$_rc"
}

# 装依赖类步骤：默认 30 分钟上限，比网络更宽松（pnpm 装几千个包在手机上确实慢）
step_deps(){
  local _o="${STEP_TMO:-0}" _l="${BOTM_DEPS_TIMEOUT:-1800}" _rc=0
  STEP_TMO="$_l"; step "$@" || _rc=$?
  STEP_TMO="$_o"; return "$_rc"
}

#------------------------------------------------------------
#  Bot 注册表
#  id|名称|类型|目录|仓库(;分隔)|二进制直链|说明|Python 上限(可选, 如 3.11)
#  类型：node / py / go / plugin / bin
#------------------------------------------------------------
DEFAULT_BOTS=(
"1|TRSS-Yunzai|node|TRSS-Yunzai|https://git.trss.me/Yunzai;https://gitee.com/TimeRainStarSky/Yunzai;https://github.com/TimeRainStarSky/Yunzai||官方维护，插件生态最好，手机首选"
"2|Miao-Yunzai|node|Miao-Yunzai|https://gitee.com/yoimiya-kokomi/Miao-Yunzai;https://github.com/yoimiya-kokomi/Miao-Yunzai||喵版 Yunzai，中文文档完整"
"3|Yunzai-Bot|node|Yunzai-Bot|https://gitee.com/Le-niao/Yunzai-Bot;https://github.com/Le-niao/Yunzai-Bot||初代版本，更新较少"
"4|Adachi-BOT|node|Adachi-BOT|https://github.com/SilveryStar/Adachi-BOT||TypeScript 编写，需 ts-node，安装较重"
"5|Zhenxun|py|zhenxun_bot|https://github.com/zhenxun-org/zhenxun_bot||需 PostgreSQL 与 playwright，手机不建议"
"6|LittlePaimon|py|LittlePaimon|https://github.com/CMHopeSunshine/LittlePaimon||原神 NoneBot2 机器人（独立运行，需另接协议端，需 Python 3.10/3.11）|3.11"
"7|ZeroBot|go|ZeroBot|https://github.com/wdvxdr1123/ZeroBot||Go 框架，需自己写 main.go"
"8|go-cqhttp|bin|go-cqhttp||[linux-arm64]https://github.com/Mrs4s/go-cqhttp/releases/latest/download/go-cqhttp_linux_arm64.tar.gz;[linux-amd64]https://github.com/Mrs4s/go-cqhttp/releases/latest/download/go-cqhttp_linux_amd64.tar.gz;[linux-armv7]https://github.com/Mrs4s/go-cqhttp/releases/latest/download/go-cqhttp_linux_armv7.tar.gz;[linux-386]https://github.com/Mrs4s/go-cqhttp/releases/latest/download/go-cqhttp_linux_386.tar.gz;[darwin-arm64]https://github.com/Mrs4s/go-cqhttp/releases/latest/download/go-cqhttp_darwin_arm64.tar.gz;[darwin-amd64]https://github.com/Mrs4s/go-cqhttp/releases/latest/download/go-cqhttp_darwin_amd64.tar.gz;[win-amd64]https://github.com/Mrs4s/go-cqhttp/releases/latest/download/go-cqhttp_windows_amd64.zip;[win-arm64]https://github.com/Mrs4s/go-cqhttp/releases/latest/download/go-cqhttp_windows_arm64.zip;[win-386]https://github.com/Mrs4s/go-cqhttp/releases/latest/download/go-cqhttp_windows_386.zip|QQ 协议端，静态二进制，全平台可用"
"9|Lagrange.OneBot|bin|Lagrange||[linux-arm64]https://github.com/LagrangeDev/Lagrange.Core/releases/download/nightly/Lagrange.OneBot_linux-arm64_net9.0_SelfContained.tar.gz;[linux-amd64]https://github.com/LagrangeDev/Lagrange.Core/releases/download/nightly/Lagrange.OneBot_linux-x64_net9.0_SelfContained.tar.gz;[linux-armv7]https://github.com/LagrangeDev/Lagrange.Core/releases/download/nightly/Lagrange.OneBot_linux-arm_net9.0_SelfContained.tar.gz;[darwin-arm64]https://github.com/LagrangeDev/Lagrange.Core/releases/download/nightly/Lagrange.OneBot_osx-arm64_net9.0_SelfContained.tar.gz;[darwin-amd64]https://github.com/LagrangeDev/Lagrange.Core/releases/download/nightly/Lagrange.OneBot_osx-x64_net9.0_SelfContained.tar.gz;[win-amd64]https://github.com/LagrangeDev/Lagrange.Core/releases/download/nightly/Lagrange.OneBot_win-x64_net9.0_SelfContained.zip|QQ 协议端，.NET 自包含，需 glibc/NET 运行时"
"10|ZeroBot-Plugin|gobuild|ZeroBot-Plugin|https://github.com/FloatTech/ZeroBot-Plugin||开箱即用的 Go 成品 Bot（自带 main.go），编译后直接跑"
)

#------------------------------------------------------------
#  远程清单：每次启动从 GitHub 拉最新 Bot 地址
#  拉不到就退回本地缓存，再退回内置默认
#------------------------------------------------------------
# 仓库内相对路径 → 候选下载地址（直连 raw → gh-proxy → jsDelivr 三节点）
# 额外自建镜像用 BOTM_EXTRA_URLS 追加（逗号分隔，__P__ 占位符替换为相对路径）
repo_urls(){
  local p="$1" x first=""
  # 用户在 settings.conf 里指定了镜像源：先走它，再按默认顺序兜底
  if [ "$CFG_GH_MIRROR" != auto ]; then
    first=$(gh_mirror_url "$CFG_GH_MIRROR" "$p")
    [ -n "$first" ] && printf '%s\n' "$first"
  fi
  while IFS= read -r x; do
    [ -n "$x" ] && [ "$x" != "$first" ] && printf '%s\n' "$x"
  done <<EOF
https://raw.githubusercontent.com/$GH_REPO/main/$p
https://gh-proxy.com/https://raw.githubusercontent.com/$GH_REPO/main/$p
https://ghproxy.mihomo.me/https://raw.githubusercontent.com/$GH_REPO/main/$p
https://cdn.jsdelivr.net/gh/$GH_REPO@main/$p
https://gcore.jsdelivr.net/gh/$GH_REPO@main/$p
https://fastly.jsdelivr.net/gh/$GH_REPO@main/$p
EOF
  local IFS=,
  for x in ${BOTM_EXTRA_URLS:-}; do
    x="${x#"${x%%[![:space:]]*}"}"   # 去前导空白
    [ -n "$x" ] && printf '%s\n' "${x//__P__/$p}"
  done
}

MANIFEST_URLS=()
while IFS= read -r u; do [ -n "$u" ] && MANIFEST_URLS+=("$u"); done < <(repo_urls bots.conf)
MANIFEST_CACHE="$BASE/bots.conf"
MANIFEST_SRC=""
BOTS=()

parse_manifest(){
  local f="$1" line id nm kd dr n=0 bad=0 out=()
  [ -s "$f" ] || return 1
  # 说明：代理返回的 HTML 错误页靠下面"至少 1 条结构合法的行"来排除，
  # 不按内容关键字过滤（否则备注里带 <html> 的正常清单会被误杀）
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in ''|'#'*) continue ;; esac
    id="${line%%|*}"; id="${id%$'\r'}"
    case "$id" in ''|*[!0-9]*) bad=$((bad+1)); continue ;; esac
    case "$line" in *\|*\|*\|*\|*) ;; *) bad=$((bad+1)); continue ;; esac
    nm=$(printf '%s' "$line" | cut -d'|' -f2)
    kd=$(printf '%s' "$line" | cut -d'|' -f3)
    dr=$(printf '%s' "$line" | cut -d'|' -f4)
    [ -n "$nm" ] || { bad=$((bad+1)); continue; }
    case "$kd" in
      node|py|go|gobuild|plugin|bin) ;;
      *) bad=$((bad+1)); continue ;;
    esac
    # 目录名不合规：整条丢弃，绝不带进安装流程
    if [ "$kd" != plugin ] || [ -n "$dr" ]; then
      safe_dir "$dr" || { warn "清单条目目录名不安全，已跳过：$nm [$dr]"; bad=$((bad+1)); continue; }
    fi
    out+=("$line"); n=$((n+1))
  done < "$f"
  [ "$n" -ge 1 ] || return 1
  BOTS=("${out[@]}")
  return 0
}

load_manifest(){
  local u tmp="$BASE/.manifest.tmp"
  # 指定清单（离线/自建清单）：BOTM_MANIFEST=/path/to/bots.conf
  if [ -n "${BOTM_MANIFEST:-}" ] && parse_manifest "$BOTM_MANIFEST" 2>/dev/null; then
    MANIFEST_SRC="指定清单 $BOTM_MANIFEST"
    return 0
  fi
  if [ "$DRYRUN" != 1 ] && command -v curl >/dev/null 2>&1; then
    # 先并发测一遍速再按快慢取：被 RST 的线路不用白等它超时
    local -a _mu=()
    while IFS= read -r u; do [ -n "$u" ] && _mu+=("$u"); done < <(order_urls "${MANIFEST_URLS[@]}")
    [ "${#_mu[@]}" -gt 0 ] || _mu=("${MANIFEST_URLS[@]}")
    for u in "${_mu[@]}"; do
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
#  清单字段安全校验：目录名只允许单层普通名字
#  没有这层校验，一条坏清单（目录为空）就能让 rm -rf 打到 $HOME
#------------------------------------------------------------
safe_dir(){
  case "$1" in
    ''|.|..) return 1 ;;
    */*|*\\*|*..*) return 1 ;;
  esac
  case "$1" in
    -*|*' '*) return 1 ;;
  esac
  return 0
}

# 只删 $HOME 下、名字合法的目录；不合规直接拒绝
rm_bot_dir(){
  local d="$1"
  lock_acquire || return 1
  if ! safe_dir "$d"; then
    warn "拒绝删除可疑目录：[$d]"
    return 1
  fi
  rm -rf "${HOME:?}/$d"
  ph_clear "$d"
}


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
  if [ "$PKG" = "brew" ]; then _hint="brew install $(pkgname "$g")"
  else _hint="$PKG install -y $(pkgname "$g")"; fi
  command -v "$cmd" >/dev/null 2>&1 || die "$cmd 仍不可用。手动装：$_hint"
}

ensure_pnpm(){
  command -v pnpm >/dev/null 2>&1 && return 0
  printf '\n%s安装 pnpm（统一用 npm 装，别用系统包管理器装 pnpm）…%s\n' "$Y" "$O" >&2
  [ "$DRYRUN" = 1 ] && return 0
  # Debian/CentOS 的 nodejs 和 npm 是分开的两个包，只装 node 会没 npm
  if ! command -v npm >/dev/null 2>&1 && [ -n "$PKG" ]; then
    lograw "\$ $PKG install npm"
    pkg_install npm >>"$LOG" 2>&1 || warn "npm 安装失败，尝试 corepack"
    hash -r
  fi
  npm i -g pnpm >>"$LOG" 2>&1 \
    || npm i -g --prefix "$HOME/.local" pnpm >>"$LOG" 2>&1 \
    || ( command -v corepack >/dev/null 2>&1 && corepack enable pnpm >>"$LOG" 2>&1 )
  hash -r
  export PATH="$HOME/.local/bin:$PATH"
  # npm 自定义 prefix（nvm / 手动改过 prefix / 部分 Android 环境）时，pnpm 会落到
  # $(npm prefix -g)/bin 而不是 PATH 里的目录，表现为"日志里明明装了却提示没装"
  if ! command -v pnpm >/dev/null 2>&1 && command -v npm >/dev/null 2>&1; then
    _gb="$(npm prefix -g 2>/dev/null)/bin"
    if [ -n "$_gb" ] && [ -x "$_gb/pnpm" ]; then
      export PATH="$_gb:$PATH"; hash -r
      ln -sf "$_gb/pnpm" "$CMDPATH/pnpm" 2>/dev/null || true
      lograw "pnpm 实际安装位置 $_gb（已加入 PATH 并链接到 $CMDPATH）"
    fi
  fi
  command -v pnpm >/dev/null 2>&1 || die "pnpm 安装失败，手动执行：npm i -g pnpm"
  ok "pnpm $(pnpm -v 2>/dev/null)"
}

# 国内链路优先走镜像（Termux / 手动 BOTM_CN=1）
cn_pref(){ [ "$OS" = termux ] || [ "${BOTM_CN:-0}" = 1 ]; }

# git 自己不看速度，国内链路常是"卡十分钟再报 RPC failed"，这里强制低速即断，
# 并且默认走 HTTP/1.1（部分代理下 HTTP/2 会中途断流）
# github 地址改写成加速前缀（gh-proxy 支持 git clone；Termux 直连 github 常被重置）
mirror_clone_url(){
  local u="$1" base="https://gh-proxy.com/"
  # 设置里选了支持 git clone 的加速前缀就优先用它
  case "$CFG_GH_MIRROR" in
    mihomo) base="https://ghproxy.mihomo.me/" ;;
    http://*|https://*)
      # 带 __P__ 的是文件模板，不能当克隆前缀；只有纯前缀式自定义镜像才用于 git clone
      case "$CFG_GH_MIRROR" in *__P__*) ;; *) base="$CFG_GH_MIRROR" ;; esac ;;
  esac
  case "$u" in
    https://github.com/*) printf '%s%s' "$base" "$u" ;;
    *) printf '' ;;
  esac
}

git_clone(){
  GIT_HTTP_LOW_SPEED_LIMIT=${BOTM_GIT_LOW:-3072} GIT_HTTP_LOW_SPEED_TIME=${BOTM_GIT_LOWTIME:-15} GIT_TERMINAL_PROMPT=0 \
  git -c http.version=HTTP/1.1 -c http.postBuffer=524288000 \
      clone --depth 1 --progress "$1" "$2"
}

#------------------------------------------------------------
#  网络下载：直连失败自动走镜像；产物校验后才落地，拒绝半截/错误页
#------------------------------------------------------------
# 下载产物是否可用：非空 + 达到最小体积 + 不是 HTML 错误页 + 压缩包 magic 头正确
# BOTM_MIN_SIZE 可调最小体积（字节，默认 1024）。
_dl_valid(){
  local f="$1" url="$2" min="${BOTM_MIN_SIZE:-1024}" head sz hx
  [ -s "$f" ] || return 1
  sz=$(wc -c <"$f" 2>/dev/null | tr -dc '0-9'); sz=${sz:-0}
  [ "$sz" -ge "$min" ] 2>/dev/null || return 1
  head=$(head -c 256 "$f" 2>/dev/null | tr -d '\000' | tr 'A-Z' 'a-z')
  # 代理 / CDN 拦截页常返回 200 的 HTML（404 页、网关错误页），非空也不能当成功
  case "$head" in
    '<!doctype html'*|'<html'*|'<!--'*|'<?xml'*) return 1 ;;
  esac
  # 压缩包按 magic 头判，避免把 HTML 或纯文本当压缩包解压
  case "$url" in
    *.zip)
      hx=$(head -c 2 "$f" 2>/dev/null | od -An -tx1 | tr -d ' \n')
      case "$hx" in 504b*) ;; *) return 1 ;; esac ;;
    *.tar.gz|*.tgz)
      hx=$(head -c 2 "$f" 2>/dev/null | od -An -tx1 | tr -d ' \n')
      case "$hx" in 1f8b*) ;; *) return 1 ;; esac ;;
    *.tar.xz)
      hx=$(head -c 6 "$f" 2>/dev/null | od -An -tx1 | tr -d ' \n')
      case "$hx" in fd377a585a00*) ;; *) return 1 ;; esac ;;
  esac
  return 0
}

dl(){
  local src="$1" dest="$2"
  [ "$DRYRUN" = 1 ] && { printf '%s   [模拟] 下载 %s%s\n' "$D" "$src" "$O" >&2; return 0; }
  local tmp="$dest.dl.$$"
  # 单源内下载到临时文件，校验通过再 mv 落地；换源时临时文件重新建，
  # 避免上一源留下的半截被 -C - 续传拼进真实产物。
  _dl_one(){
    local u="$1"
    rm -f "$tmp"
    # --speed-limit/--speed-time：低于 3KB/s 撑不过 12 秒就判失败，别一直挂着
    # -C -：同源重试时断了续传，不从头再来
    if curl -fL --retry 2 --retry-delay 2 --connect-timeout 15 --max-time 1800 \
         --speed-limit 3072 --speed-time 12 -C - --progress-bar \
         -o "$tmp" "$u" 2>/dev/null && _dl_valid "$tmp" "$u"; then
      mv -f "$tmp" "$dest"; return 0
    fi
    rm -f "$tmp"; return 1
  }
  if _dl_one "$src"; then return 0; fi
  case "$src" in
    https://github.com/*|https://raw.githubusercontent.com/*) ;;
    *) rm -f "$dest"; return 1 ;;
  esac
  # 加速镜像按顺序试：用户指定的优先，其次 gh-proxy.com / ghproxy.mihomo.me
  # （实测 ghproxy.net / ghfast.top / github.moeyy.xyz / gh.wuliya.xin / abskoop 已挂或 503，不放进来）
  case "$CFG_GH_MIRROR" in
    mihomo) local gp1="https://ghproxy.mihomo.me/" gp2="https://gh-proxy.com/" ;;
    *)      local gp1="https://gh-proxy.com/" gp2="https://ghproxy.mihomo.me/" ;;
  esac
  local gp
  for gp in "$gp1" "$gp2"; do
    warn "直连失败，走镜像重试：${gp#https://}"
    if _dl_one "${gp}$src"; then return 0; fi
  done
  # 再兜一层 jsDelivr：raw 地址可以改写成 CDN 形式，国内多能直连
  case "$src" in
    https://raw.githubusercontent.com/*/*/*/*)
      local rest us rp rf jd
      rest="${src#https://raw.githubusercontent.com/}"
      us="${rest%%/*}"; rest="${rest#*/}"
      rp="${rest%%/*}"; rf="${rest#*/}"
      jd="https://cdn.jsdelivr.net/gh/$us/$rp@$rf"
      warn "走 jsDelivr：${jd#https://}"
      if _dl_one "$jd"; then return 0; fi ;;
  esac
  rm -f "$dest" "$tmp"
  return 1
}

#------------------------------------------------------------
#  Node 版本兜底：系统源太旧就装官方 LTS 到 ~/.local/node
#  （CentOS 7 / Debian 11 / 部分 WSL 的系统 nodejs 只有 10~12，
#    Yunzai 系至少要 18，不处理就是装完跑不起来）
#------------------------------------------------------------
NODE_DIR="$HOME/.local/node"
node_major(){ node -v 2>/dev/null | sed 's/^v//' | cut -d. -f1; }
node_plat(){
  case "$OS-$ARCH" in
    macos-arm64) echo darwin-arm64 ;;
    macos-amd64) echo darwin-x64 ;;
    msys-*)      echo win-x64 ;;
    *-arm64)     echo linux-arm64 ;;
    *-armv7)     echo linux-armv7l ;;
    *-386)       echo linux-x86 ;;
    *)           echo linux-x64 ;;
  esac
}
ensure_node(){
  local cur plat name url
  cur=$(node_major)
  if [ -n "$cur" ] && [ "$cur" -ge 18 ] 2>/dev/null; then
    ok "Node v$cur 满足要求（≥18）"
    # Yunzai 系最新依赖里有包声明 engines ≥22（如 @puppeteer/browsers），Node 18/20 会刷 engines 告警
    [ "$cur" -lt 22 ] && warn "Node v$cur 偏低：部分 Yunzai 依赖声明需 Node ≥22，出现 engines 告警属正常，跑不起来时先升级 Node"
    return 0
  fi
  if [ -n "$cur" ]; then
    warn "检测到 Node v$cur，低于 18，Yunzai 系跑不起来，改用官方 LTS"
  fi
  need curl curl
  # 先按平台包装一次（Arch/Alpine/Termux 的源通常都是新版），失败不致命
  if [ "$DRYRUN" = 1 ]; then
    printf '%s   [模拟] 安装 nodejs 并校验版本%s\n' "$D" "$O" >&2
    return 0
  fi
  if [ -n "$PKG" ]; then
    lograw "\$ $PKG install $(pkgname node)"
    pkg_install node 2>&1 | tee -a "$LOG" || true
    hash -r
  fi
  cur=$(node_major)
  if [ -n "$cur" ] && [ "$cur" -ge 18 ] 2>/dev/null; then
    ok "Node v$cur 已就绪"
    return 0
  fi

  if [ "$OS" = termux ]; then
    die "Termux 自带源应能装到新版 Node；请先 pkg update && pkg install -y nodejs 后重试"
  fi
  if [ "$OS" = msys ]; then
    die "MSYS2 请执行：pacman -S --needed mingw-w64-x86_64-nodejs 后重试"
  fi

  plat=$(node_plat)
  say "下载 Node LTS（$plat）"
  [ "$DRYRUN" = 1 ] && { printf '%s   [模拟] 下载 node-v22 latest %s 到 %s%s\n' "$D" "$plat" "$NODE_DIR" "$O" >&2; return 0; }
  name=$(curl -fsSL --max-time 20 "https://nodejs.org/dist/latest-v22.x/SHASUMS256.txt" 2>/dev/null \
         | grep -o "node-v[0-9.]*-$plat.tar.gz" | head -1)
  [ -n "$name" ] || die "取不到 Node 版本号（网络问题）。手动装 Node 18+ 后重试"
  url="https://nodejs.org/dist/latest-v22.x/$name"
  mkdir -p "$NODE_DIR" || die "建不了 $NODE_DIR"
  dl "$url" "$BASE/node.tar.gz" || die "Node 下载失败：$url"
  tar -xzf "$BASE/node.tar.gz" -C "$NODE_DIR" --strip-components=1 2>>"$LOG" \
    || die "Node 解压失败，看日志 $LOG"
  rm -f "$BASE/node.tar.gz"
  export PATH="$NODE_DIR/bin:$PATH"
  hash -r
  cur=$(node_major)
  [ -n "$cur" ] && [ "$cur" -ge 18 ] 2>/dev/null || die "Node 仍不可用，检查 $NODE_DIR/bin"
  ok "已装 Node $(node -v) → $NODE_DIR（后续启动脚本已带上这个 PATH）"
  NODE_PREFIX_LINE="export PATH=\"$NODE_DIR/bin:\$PATH\""
}

#------------------------------------------------------------
#  redis：Yunzai 系硬依赖，没有它 Bot 启动即退出
#------------------------------------------------------------
ensure_redis(){
  if [ "$DRYRUN" = 1 ]; then
    printf '%s   [模拟] 确保 redis 可用并启动（6379）%s\n' "$D" "$O" >&2
    return 0
  fi
  if ! command -v redis-server >/dev/null 2>&1; then
    if [ "$OS" = msys ]; then
      warn "Windows/MSYS2 没有 redis 包：请装 Memurai，或用 Docker 跑 redis，否则 Yunzai 系起不来"
      return 0
    fi
    say "安装 redis（Yunzai 系必需）"
    pkg_install redis >>"$LOG" 2>&1 || warn "redis 装不上，自动更新索引再试"
    hash -r
    command -v redis-server >/dev/null 2>&1 || { pkg_update >>"$LOG" 2>&1; pkg_install redis >>"$LOG" 2>&1; hash -r; }
  fi
  command -v redis-server >/dev/null 2>&1 || { warn "redis-server 仍不可用，Bot 启动时会报 Redis 连接错误"; return 0; }
  if command -v redis-cli >/dev/null 2>&1 && redis-cli ping 2>/dev/null | grep -q PONG; then
    ok "redis 已在运行"
    return 0
  fi
  [ "$DRYRUN" = 1 ] && { printf '%s   [模拟] redis-server --daemonize yes%s\n' "$D" "$O" >&2; return 0; }
  redis-server --daemonize yes --port 6379 >>"$LOG" 2>&1 || true
  sleep 1
  if command -v redis-cli >/dev/null 2>&1; then
    if redis-cli ping 2>/dev/null | grep -q PONG; then
      ok "redis 已启动（6379）"
    else
      warn "redis 启动失败，见 $LOG"
    fi
  else
    ok "已执行 redis 启动命令"
  fi
}

#------------------------------------------------------------
#  依赖安装：失败自动换国内镜像
#------------------------------------------------------------
pnpm_install(){
  local dir="$1" out rc reg="${CFG_NPM_REGISTRY:-https://registry.npmmirror.com}"
  if [ "$DRYRUN" = 1 ]; then
    printf '%s   [模拟] cd %s && pnpm i%s\n' "$D" "$dir" "$O" >&2; return 0
  fi
  ( cd "$dir" || exit 1
    # pnpm 10 起默认不跑依赖的构建脚本：esbuild / puppeteer 这类包的 postinstall 被跳过，
    # 不但会让 pnpm 以非 0 退出，还会让项目自己的 pnpm 预检（pnpm start）直接失败。
    # 识别到该提示就用“允许构建”再跑一遍，别把它当普通失败吞掉。
    _pnpm_try(){
      out=$(pnpm "$@" 2>&1); rc=$?
      printf '%s\n' "$out" | tee -a "$LOG"
      if printf '%s' "$out" | grep -q 'ERR_PNPM_IGNORED_BUILDS'; then
        echo "  ! 当前 pnpm 默认跳过依赖构建脚本，改为允许构建后重跑" | tee -a "$LOG"
        out=$(pnpm "$@" --config.dangerously-allow-all-builds=true 2>&1); rc=$?
        printf '%s\n' "$out" | tee -a "$LOG"
        if [ "$rc" != 0 ]; then
          out=$(pnpm "$@" --config.dangerouslyAllowAllBuilds=true 2>&1); rc=$?
          printf '%s\n' "$out" | tee -a "$LOG"
        fi
      fi
      return "$rc"
    }
    if cn_pref; then
      # 国内直连 registry.npmjs.org 常常几十 KB/s，先镜像能省掉一大半等待
      echo "  · 国内网络：优先 npm 镜像 $reg" | tee -a "$LOG"
      _pnpm_try i --registry="$reg" && exit 0
      echo "  ! 镜像失败，退回默认源重试" | tee -a "$LOG"
      _pnpm_try i
      exit $?
    fi
    _pnpm_try i && exit 0
    echo "  ! 默认源失败，切 npm 镜像 $reg 重试" | tee -a "$LOG"
    _pnpm_try i --registry="$reg"
    exit $? )
}

py_pip(){
  local dir="$1"; shift
  if [ "$DRYRUN" = 1 ]; then
    printf '%s   [模拟] cd %s && pip install %s%s\n' "$D" "$dir" "$*" "$O" >&2; return 0
  fi
  ( cd "$dir" || exit 1
    _PIPOPT="--timeout 15 --retries 2"
    _TUNA="${CFG_PIP_INDEX:-https://pypi.tuna.tsinghua.edu.cn/simple}"
    if cn_pref; then
      echo "  · 国内网络：优先 PyPI 镜像 $_TUNA" | tee -a "$LOG"
      .venv/bin/pip install $_PIPOPT -i "$_TUNA" "$@" 2>&1 | tee -a "$LOG"; [ "${PIPESTATUS[0]}" = 0 ] && exit 0
      .venv/bin/pip install $_PIPOPT "$@" 2>&1 | tee -a "$LOG"; [ "${PIPESTATUS[0]}" = 0 ] && exit 0
    else
      .venv/bin/pip install $_PIPOPT "$@" 2>&1 | tee -a "$LOG"; [ "${PIPESTATUS[0]}" = 0 ] && exit 0
      echo "  ! 默认源失败，切清华镜像重试" | tee -a "$LOG"
      .venv/bin/pip install $_PIPOPT -i "$_TUNA" "$@" 2>&1 | tee -a "$LOG"
      [ "${PIPESTATUS[0]}" = 0 ] && exit 0
    fi
    # 老项目把版本钉死（numpy 1.24 / pillow 9.5 / shapely 1.x 之类）时，
    # 锁文件在新解释器上根本编不出来，改走 pyproject 的区间依赖往往能装上。
    if [ -f pyproject.toml ]; then
      echo "  ! 锁文件装不上，改按 pyproject.toml 的区间依赖重试" | tee -a "$LOG"
      .venv/bin/pip install . 2>&1 | tee -a "$LOG"
      exit "${PIPESTATUS[0]}"
    fi
    exit 1 )
}

#------------------------------------------------------------
#  仓库拉取（多源回退 + 落地校验）
#------------------------------------------------------------
# 从 "url1;url2;url3" 里取第一个地址（run.sh 自愈用，不参与轮询）
first_repo(){
  local list="$1" IFS=';'
  for u in $list; do [ -n "$u" ] && { printf '%s' "$u"; return 0; }; done
  return 1
}

clone_repo(){
  local name="$1" dest="$HOME/$1" repos="$2" u tmp keep
  safe_dir "$name" || die "清单里的目录名不安全：[$name]，已中止"
  [ "$DRYRUN" = 1 ] && { printf '%s   [模拟] 克隆到 %s（成功后才替换旧目录）%s\n' "$D" "$dest" "$O" >&2; return 0; }
  keep="$BASE/.keep.$$"
  rm -rf "$keep"; mkdir -p "$keep"
  # 重装时保住用户自己的配置（各项目配置目录约定不同，这里只保常见几种）
  if [ -d "$dest" ]; then
    local k
    for k in config config.yml appsettings.json .env; do
      [ -e "$dest/$k" ] && cp -R "$dest/$k" "$keep/$k" 2>/dev/null
    done
  fi
  local IFS=';' tries="${BOTM_CLONE_TRIES:-2}" mir="" t
  # IFS 在此处为 ';'，$(seq 1 N) 的换行不会切分（会拼成 "1<换行>2"），所以重试必须用算术循环
  case "$tries" in ''|*[!0-9]*) tries=2 ;; esac
  [ "$tries" -ge 1 ] 2>/dev/null || tries=2
  for u in $repos; do
    [ -n "$u" ] || continue
    [ -n "$mir" ] || mir=$(mirror_clone_url "$u")
    tmp="$BASE/.clone.$$"
    rm -rf "$tmp"
    t=1
    while [ "$t" -le "$tries" ]; do
      [ "$t" -gt 1 ] && { warn "同一源第 $t 次重试（网络抖动很常见）"; sleep 2; rm -rf "$tmp"; }
      step_net "拉取代码：$u" git_clone "$u" "$tmp"
      [ -d "$tmp" ] && [ -n "$(ls -A "$tmp" 2>/dev/null)" ] && break
      t=$((t+1))
    done
    if [ -d "$tmp" ] && [ -n "$(ls -A "$tmp" 2>/dev/null)" ]; then
      rm -rf "$dest.old.$$"
      [ -d "$dest" ] && mv "$dest" "$dest.old.$$"
      mv "$tmp" "$dest" || { [ -d "$dest.old.$$" ] && mv "$dest.old.$$" "$dest"; rm -rf "$tmp"; unset IFS; die "替换目录失败，已回滚"; }
      rm -rf "$dest.old.$$"
      # 还原配置
      local k
      for k in config config.yml appsettings.json .env; do
        [ -e "$keep/$k" ] || continue
        if [ -d "$keep/$k" ]; then
          mkdir -p "$dest/$k"; cp -R "$keep/$k/." "$dest/$k"/ 2>/dev/null
        else
          mkdir -p "$(dirname "$dest/$k")"; cp -R "$keep/$k" "$dest/$k" 2>/dev/null
        fi
      done
      rm -rf "$keep"
      unset IFS
      ok "代码已就位（旧配置已保留）"
      return 0
    fi
    rm -rf "$tmp"
    warn "该源未落地，换下一个"
  done
  # 所有直连都失败：把 github 源套上加速前缀再试一轮（真机最常见的就是 github 被重置）
  if [ -n "$mir" ]; then
    warn "直连全失败，改用加速镜像重试：${mir}"
    tmp="$BASE/.clone.$$"; rm -rf "$tmp"
    step_net "镜像拉取代码" git_clone "$mir" "$tmp"
    if [ -d "$tmp" ] && [ -n "$(ls -A "$tmp" 2>/dev/null)" ]; then
      rm -rf "$dest.old.$$"
      [ -d "$dest" ] && mv "$dest" "$dest.old.$$"
      if mv "$tmp" "$dest"; then
        rm -rf "$dest.old.$$"
        local k
        for k in config config.yml appsettings.json .env; do
          [ -e "$keep/$k" ] || continue
          cp -R "$keep/$k" "$dest/$k" 2>/dev/null
        done
        rm -rf "$keep"; unset IFS
        ok "代码已就位（走镜像，旧配置已保留）"
        return 0
      fi
      [ -d "$dest.old.$$" ] && mv "$dest.old.$$" "$dest"
      rm -rf "$tmp"
    fi
    rm -rf "$tmp"
  fi
  unset IFS
  rm -rf "$keep"
  die "所有代码源均失败，请检查网络（原有安装未被删除）"
}

# Termux 没有 /usr/bin/env：给生成的脚本挑一个真能用的 shebang
bash_shebang(){
  if [ -n "$PREFIX" ] && [ -x "$PREFIX/bin/bash" ]; then printf '#!%s/bin/bash\n' "$PREFIX"
  else printf '#!/usr/bin/env bash\n'; fi
}

write_start(){
  local dir="$HOME/$1" cmd="$2" need_redis="${3:-}" repo="${4:-}" pre="${NODE_PREFIX_LINE:-}"
  local reg="${CFG_NPM_REGISTRY:-${NPM_REGISTRY:-}}"
  [ "$DRYRUN" = 1 ] && { printf '%s   [模拟] 写 start.sh：%s%s\n' "$D" "$cmd" "$O" >&2; return 0; }
  {
    bash_shebang
    cat <<'EOW'
cd "$(dirname "$0")" || exit 1
# 记下自己的 PID，方便 hzab status / stop 精确找到进程
echo $$ > "$(dirname "$0")/.run.pid"
# 清掉上一轮 stop 留下的标记，允许本轮守护在崩溃时重启
rm -f .stop
EOW
    [ -n "$pre" ] && printf '%s\n' "$pre"
    # 自愈：代码目录被删/拉取中断/依赖被清时，启动前自己补回来，不用重新装一遍
    if [ -n "$repo" ]; then
      cat <<EOW
if [ ! -e package.json ] && [ ! -e bot.py ] && [ ! -e main.go ] && [ ! -e go.mod ]; then
  echo "代码目录不完整，自动重新拉取…"
  git clone --depth 1 $repo . || { echo "拉取失败，检查网络后重跑本脚本"; exit 1; }
fi
EOW
      case "$cmd" in
        *pnpm*|*node\ .*|*node\ *)
          cat <<EOW
if [ ! -d node_modules ]; then
  echo "依赖缺失，自动安装（几分钟）…"
  pnpm i${reg:+ --registry=$reg} || { echo "依赖安装失败"; exit 1; }
fi
EOW
          ;;
      esac
    fi
    if [ "$need_redis" = redis ]; then
      cat <<'EOW'
# 每次启动前确保 redis 在跑（Yunzai 系没有 redis 会直接退出）
if command -v redis-server >/dev/null 2>&1; then
  redis-cli ping >/dev/null 2>&1 || redis-server --daemonize yes --port 6379 >/dev/null 2>&1
fi
EOW
    fi
    printf "BOTM_SETTINGS='%s'\n" "$SETTINGS"
    cat <<'EOW'
# 崩溃自动重启（看门狗）：settings.conf 里 auto_restart=1 时生效（默认开）
_ar=1
if [ -f "$BOTM_SETTINGS" ]; then
  _ar=$(sed -n 's/^auto_restart=//p' "$BOTM_SETTINGS" 2>/dev/null | head -n1)
  [ -n "$_ar" ] || _ar=1
fi
if [ "$_ar" = 1 ] && [ "${BOTM_NO_WATCHDOG:-0}" != 1 ]; then
  _child=""
  _delay=3
  _killchild(){
    local c
    if command -v pgrep >/dev/null 2>&1; then
      for c in $(pgrep -P "$1" 2>/dev/null); do _killchild "$c"; done
    fi
    kill "$1" 2>/dev/null
  }
  _stopnow(){
    : > .stop
    [ -n "$_child" ] && _killchild "$_child"
  }
  trap '_stopnow; exit 130' INT TERM
  while :; do
    _t0=$(date +%s 2>/dev/null || echo 0)
EOW
    printf '    %s &\n' "$cmd"
    cat <<'EOW'
    _child=$!
    wait "$_child"
    _rc=$?
    _child=""
    if [ -f .stop ]; then rm -f .stop; break; fi
    _t1=$(date +%s 2>/dev/null || echo 0)
    if [ $((_t1 - _t0)) -ge 30 ]; then _delay=3; fi
    echo "[守护] 进程退出（退出码 $_rc），${_delay} 秒后自动重启；要停就按 Ctrl+C 或 hzab stop"
    sleep "$_delay" &
    _child=$!
    wait "$_child" 2>/dev/null
    _child=""
    if [ -f .stop ]; then rm -f .stop; break; fi
    _delay=$((_delay * 2))
    [ "$_delay" -gt 60 ] && _delay=60
  done
  echo "[守护] 已收到停止信号，不再自动重启"
  exit "${_rc:-0}"
fi
EOW
    printf '%s\n' "$cmd"
  } > "$dir/run.sh"
  chmod +x "$dir/run.sh" 2>/dev/null
  {
    bash_shebang
    printf 'cd "$(dirname "$0")" || exit 1\n'
    printf 'bash ./run.sh\n'
    printf 'code=$?\n'
    printf 'echo\n'
    printf 'echo "★ 程序已退出（退出码 $code）。按回车关闭窗口。"\n'
    printf 'read -r _\n'
  } > "$dir/start.sh"
  chmod +x "$dir/start.sh" 2>/dev/null
}

#------------------------------------------------------------
#  各类型安装器
#------------------------------------------------------------
inst_node(){
  local name="$1" dir="$2" repos="$3" entry="" startcmd="" rs="" fresh="${BOTM_FRESH:-0}"
  need git git; ensure_node; ensure_pnpm
  # 断点续装：上次代码已经拉完就直接用，不再整包重下一遍
  if [ "$DRYRUN" != 1 ] && [ "$fresh" != 1 ] && ph_ok "$dir" clone && [ -f "$HOME/$dir/package.json" ]; then
    ok "代码已就绪，接着上次继续（跳过拉取）"
  else
    ph_run "$dir" clone
    clone_repo "$dir" "$repos"
    ph_add "$dir" clone
    ph_end "$dir"
  fi
  if [ "$DRYRUN" != 1 ]; then cd "$HOME/$dir" || die "进不去 ~/$dir"; fi
  if [ "$DRYRUN" = 1 ] || [ -f package.json ]; then
    if [ "$DRYRUN" != 1 ] && [ "$fresh" != 1 ] && ph_ok "$dir" deps && [ -d "$HOME/$dir/node_modules" ]; then
      ok "依赖已装好，接着上次继续（跳过 pnpm i）"
    else
      say "安装 Node 依赖（首次较慢；Ctrl+C 中止后重跑会从这一步接着装）"
      ph_run "$dir" deps
      if pnpm_install "$HOME/$dir"; then
        ph_add "$dir" deps
        ph_end "$dir"
      else
        warn "依赖安装有报错，可进目录手动 pnpm i 再试（重跑会跳过已下好的包）"
      fi
    fi
  fi
  if [ "$DRYRUN" = 1 ]; then
    # 模拟模式下没克隆仓库，按项目实际入口给个接近真实的命令
    # （Adachi-BOT 有 tsconfig，真正跑的是 pnpm start → ts-node app.ts）
    case "$name" in Adachi-BOT) entry="" ;; *) entry="app" ;; esac
  elif [ -f tsconfig.json ]; then
    entry=""
  elif [ -f app.js ]; then entry="app"
  elif [ -f app.ts ]; then entry="app.ts"
  elif [ -f index.js ]; then entry="index"
  elif [ -f bot.js ]; then entry="bot"
  else entry=""
  fi
  case "$name" in
    TRSS-Yunzai|Miao-Yunzai|Yunzai-Bot|Adachi-BOT) ensure_redis; rs=redis ;;
    *) rs="" ;;
  esac
  if [ -n "$entry" ]; then startcmd="node $entry"; else startcmd="pnpm start"; fi
  write_start "$dir" "$startcmd" "$rs" "$(first_repo "$repos" 2>/dev/null)"
  [ "$DRYRUN" = 1 ] || ph_add "$dir" start
  ok "启动脚本：~/$dir/start.sh（实际执行：$startcmd）"
}

make_venv(){
  local pyb="$1" d="$2"
  "$pyb" -m venv "$d" >>"$LOG" 2>&1 && return 0
  # 很多发行版的 python3.X 装了却没带 ensurepip（python3.11-venv 没装就是这样），
  # venv 会在 ensurepip 那步失败；--without-pip 能建出环境，再补一份 pip 即可
  warn "venv 创建失败（多半是没装 ensurepip），改用 --without-pip + get-pip 兜底"
  rm -rf "$d"
  "$pyb" -m venv --without-pip "$d" >>"$LOG" 2>&1 || { rm -rf "$d"; return 1; }
  if command -v curl >/dev/null 2>&1 \
     && curl -fsSL --connect-timeout 10 --max-time 120 -o "$BASE/get-pip.py" https://bootstrap.pypa.io/get-pip.py 2>/dev/null; then
    if "$d/bin/python" "$BASE/get-pip.py" >>"$LOG" 2>&1; then rm -f "$BASE/get-pip.py"; return 0; fi
  fi
  rm -f "$BASE/get-pip.py"
  rm -rf "$d"
  return 1
}

inst_py(){
  local name="$1" dir="$2" repos="$3" pymax="${4:-}" pyb="" j pyver="" alt="" maxm="" k=0
  if [ "$OS" = termux ]; then
    warn "$name 的依赖含 C 扩展（numpy/uvloop/shapely 之类），纯 Termux 往往编译失败"
    warn "装不上就进 proot-distro 的 Ubuntu：pkg install proot-distro && proot-distro install ubuntu"
  fi
  need git git
  # 解释器兜底：Debian/Ubuntu/Alpine/RedHat 只有 python3，没有 python 别名
  if command -v python3 >/dev/null 2>&1; then pyb=python3
  elif command -v python >/dev/null 2>&1;  then pyb=python
  else
    pkg_install python >>"$LOG" 2>&1 || true
    hash -r
    command -v python3 >/dev/null 2>&1 && pyb=python3 || command -v python >/dev/null 2>&1 && pyb=python \
      || die "Python 不可用：请手动安装 Python 3.10+ 后重试"
  fi
  # 清单里写了 pymax 的（如 LittlePaimon 锁死 numpy 1.24 / pillow 9.5 / shapely 1.x），
  # 优先找一台满足上限的解释器；新版 Python 编不出老依赖的轮子，强行装只会失败
  if [ -n "$pymax" ]; then
    local maxm="${pymax#*.}"
    case "$maxm" in ''|*[!0-9]*) maxm=11 ;; esac
    j="$maxm"
    while [ "$j" -ge 9 ]; do
      if command -v "python3.$j" >/dev/null 2>&1; then pyb="python3.$j"; break; fi
      j=$((j-1))
    done
    # 一个都没找到（Termux 只有 python3.12 就是这种）：提前把话说清楚，别装到一半才炸
    if [ "$DRYRUN" != 1 ]; then
      _cv=$("$pyb" -c 'import sys;print(sys.version_info[1])' 2>/dev/null || true)
      case "$_cv" in
        ''|*[!0-9]*) : ;;
        *) [ "$_cv" -gt "$maxm" ] && warn "这台机器只有 $pyb（3.$_cv），该 Bot 依赖锁在 3.$maxm 及以下，继续装很可能失败；手机端建议先 pkg install proot-distro && proot-distro install ubuntu，进 Ubuntu 容器再装" ;;
      esac
    fi
  fi
  if [ "$DRYRUN" != 1 ]; then
    [ "$OS" = debian ] && { pkg_install venv >>"$LOG" 2>&1 || warn "python3-venv 装不上，venv 创建可能失败"; }
    [ "$OS" = alpine ] && { pkg_install "python3-dev" >>"$LOG" 2>&1; pkg_install build >>"$LOG" 2>&1; }
  fi
  clone_repo "$dir" "$repos"
  if [ "$DRYRUN" != 1 ]; then
    cd "$HOME/$dir" || die "进不去 ~/$dir"
    if ! make_venv "$pyb" .venv; then
      # 有的发行版 python3.X 没带 ensurepip，apt 里对应包叫 python3.X-venv
      [ -n "$PKG" ] && { pkg_install venv >>"$LOG" 2>&1 || true; }
      if ! make_venv "$pyb" .venv; then
        # 再往下找一个真能建出 venv 的版本（系统里的 python3.11 可能是残缺构建）
        alt=""
        if [ -n "$pymax" ]; then
          maxm="${pymax#*.}"
          case "$maxm" in ''|*[!0-9]*) maxm=11 ;; esac
          k=$((maxm-1))
          while [ "$k" -ge 9 ]; do
            if command -v "python3.$k" >/dev/null 2>&1 && make_venv "python3.$k" .venv; then alt="python3.$k"; break; fi
            k=$((k-1))
          done
        fi
        [ -n "$alt" ] || die "虚拟环境创建失败：$pyb 建不出 venv（Debian 系装 python3-venv / python3.11-venv，或手动建 .venv）"
        warn "$pyb 建不出 venv，改用 $alt"
      fi
    fi
    .venv/bin/pip install -U pip -q >>"$LOG" 2>&1 || true
    pyver=$(.venv/bin/python -c 'import sys;print("%d.%d"%sys.version_info[:2])' 2>/dev/null)
    case "$pyver" in
      3.1[0-9]|3.[2-9]*) ;;
      *) warn "Python $pyver 偏低，该 Bot 建议 3.10 以上" ;;
    esac
    if [ -n "$pymax" ] && [ "$(printf '%s\n%s\n' "$pymax" "$pyver" | sort -V | tail -1)" = "$pyver" ] && [ "$pyver" != "$pymax" ]; then
      warn "该 Bot 只支持到 Python $pymax，当前 $pyver；依赖可能装不上（先装 python$pymax 再重试）"
    fi
  fi
  # 依赖：优先 requirements.txt（各项目锁定的可运行清单，兼容性最好）；
  # 没有 requirements 才走 pyproject 可编辑安装
  if [ -f "$HOME/$dir/requirements.txt" ]; then
    py_pip "$HOME/$dir" -r requirements.txt || warn "Python 依赖有报错，可进目录手动重试"
  elif [ -f "$HOME/$dir/pyproject.toml" ]; then
    py_pip "$HOME/$dir" -e . || warn "Python 依赖有报错，可进目录手动重试"
  fi
  # 入口：根目录 bot.py 优先（LittlePaimon 固定 bot.py）；Zhenxun 没有 __main__.py，
  # 必须走 CLI 模块 zhenxun.cli
  if [ -f "$HOME/$dir/bot.py" ] || [ "$name" = "LittlePaimon" ]; then
    write_start "$dir" '.venv/bin/python bot.py' "" "$(first_repo "$repos" 2>/dev/null)"
  else
    write_start "$dir" '.venv/bin/python -m zhenxun.cli' "" "$(first_repo "$repos" 2>/dev/null)"
  fi
}

inst_go(){
  local name="$1" dir="$2" repos="$3"
  need git git; need go go
  clone_repo "$dir" "$repos"
  if [ "$DRYRUN" != 1 ]; then cd "$HOME/$dir" || die "进不去 ~/$dir"; fi
  if ! step_net "拉取 Go 依赖" go mod download; then
    warn "直连 GOPROXY 失败，切 goproxy.cn 重试"
    step_net "拉取 Go 依赖（镜像）" env GOPROXY=https://goproxy.cn,direct go mod download \
      || warn "Go 依赖仍失败，手动设 GOPROXY 后重试"
  fi
  write_start "$dir" 'go run .' "" "$(first_repo "$repos" 2>/dev/null)"
  [ -f "$HOME/$dir/main.go" ] || warn "ZeroBot 是框架，没有 main.go，要先自己写入口才能 go run ."
}

inst_gobuild(){
  local name="$1" dir="$2" repos="$3"
  need git git; need go go
  clone_repo "$dir" "$repos"
  if [ "$DRYRUN" != 1 ]; then cd "$HOME/$dir" || die "进不去 ~/$dir"; fi
  if ! step_net "拉取 Go 依赖" go mod tidy; then
    warn "直连失败，切 goproxy.cn 重试"
    step_net "拉取 Go 依赖（镜像）" env GOPROXY=https://goproxy.cn,direct go mod tidy \
      || die "Go 依赖拉取失败，请设置 GOPROXY 后重试"
  fi
  # ZeroBot-Plugin 这类项目要先 go generate 生成插件注册表，否则编译报 no matching files
  if [ "$DRYRUN" != 1 ] && [ -f main.go ] && grep -q "go:generate" main.go; then
    step "生成插件注册表（go generate）" go generate main.go \
      || warn "go generate 有报错，编译可能失败"
  fi
  step "编译二进制" go build -o bot . || die "编译失败，看上面的报错"
  write_start "$dir" "./bot" "" "$(first_repo "$repos" 2>/dev/null)"
  ok "已编译：~/$dir/bot"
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
  case "$url" in
    *.zip)          need unzip unzip ;;
    *.tar.gz|*.tgz|*.tar.xz) need tar tar ;;
  esac
  case "$url" in
    *.tar.gz|*.tgz) ext="tar.gz" ;;
    *.tar.xz)       ext="tar.xz" ;;
    *.zip)          ext="zip" ;;
    *)              ext="${url##*.}" ;;
  esac
  say "平台 $OSNAME / $ARCH → ${url##*/}"
  if [ "$DRYRUN" = 1 ]; then
    printf '%s   [模拟] 下载并解压到 %s，然后生成启动脚本%s\n' "$D" "$HOME/$dir" "$O" >&2
    write_start "$dir" "./$name"
    return 0
  fi
  mkdir -p "$HOME/$dir" || die "建不了目录 $HOME/$dir"
  step_net "下载 $name" dl "$url" "$HOME/$dir/pkg.$ext" || die "下载失败：$url"
  if [ "$ext" = "zip" ]; then
    step "解压" unzip -o -q "$HOME/$dir/pkg.zip" -d "$HOME/$dir" || die "解压失败，重跑一次"
  else
    step "解压" tar -xf "$HOME/$dir/pkg.$ext" -C "$HOME/$dir" || die "解压失败，重跑一次"
  fi
  rm -f "$HOME/$dir/pkg."*
  exe=$(find "$HOME/$dir" -maxdepth 8 -type f \( -name "go-cqhttp" -o -name "go-cqhttp.exe" \
        -o -name "Lagrange.OneBot" -o -name "Lagrange.OneBot.exe" \) 2>/dev/null | head -1)
  [ -n "$exe" ] || die "解压完成但找不到可执行文件，请手动看 ~/$dir"
  # Lagrange 的包会解到 bin/Release/netX/publish/ 下面，配置也要写在那里，
  # 所以把可执行文件所在的整层内容挪到目录顶层，避免用户找不到 appsettings.json
  exedir=$(dirname "$exe")
  if [ "$exedir" != "$HOME/$dir" ]; then
    say "整理解压目录（可执行文件在子目录里，已挪到顶层）"
    top="${exedir#"$HOME/$dir/"}"; top="${top%%/*}"
    stage="$BASE/.stage.$$"
    rm -rf "$stage"; mkdir -p "$stage"
    if cp -R "$exedir"/. "$stage"/ 2>>"$LOG"; then
      [ -n "$top" ] && [ "$top" != "$exedir" ] && rm -rf "${HOME:?}/${dir:?}/$top"
      cp -R "$stage"/. "$HOME/$dir"/ 2>>"$LOG"
      rm -rf "$stage"
      exe="$HOME/$dir/$(basename "$exe")"
      [ -f "$exe" ] || die "整理后找不到可执行文件，请手动看 ~/$dir"
    else
      warn "整理失败，可执行文件仍在子目录：$exedir"
    fi
  fi
  chmod +x "$exe" 2>/dev/null
  ok "可执行文件：$exe"
  case "$name" in
    go-cqhttp)   warn "配置文件回菜单按 p 生成，不要用它的交互式向导（会写坏）" ;;
    Lagrange*)   [ "$OS" = termux ] && warn "Lagrange 依赖 glibc：Termux 下报 not found 属正常，换 go-cqhttp 或进 proot" ;;
  esac
  write_start "$dir" "./$(basename "$exe")"
}

#------------------------------------------------------------
#  安装主流程
#------------------------------------------------------------
do_install(){
  local line="$1" id name kind dir repos binurl note pname=""
  lock_acquire || return 1
  id=$(f "$line" 1); name=$(f "$line" 2); kind=$(f "$line" 3)
  dir=$(f "$line" 4); repos=$(f "$line" 5); binurl=$(f "$line" 6); note=$(f "$line" 7)

  case "$name" in
    TRSS-Yunzai|Yunzai-Bot|Adachi-BOT|ZeroBot|ZeroBot-Plugin|Zhenxun|LittlePaimon) pname="需接协议端（装完按 p 配）" ;;
    Miao-Yunzai)   pname="自带 icqq，可直接登录" ;;
    go-cqhttp|Lagrange.OneBot) pname="它本身就是协议端" ;;
    *)             pname="待配置" ;;
  esac
  ptip="装完会问你要不要立刻接协议端；也可随时在主菜单按 p 进入协议端管理。"

  local extra=""
  [ -d "$HOME/$dir" ] && extra="\n注意：目录已存在，重装会重建（config 等常用配置会自动保留）"
  disk_precheck 1500 >&2 || return
  confirm "确认安装 $name" "类型：$kind\n目录：~/$dir\n说明：$note\n协议端：$pname$extra\n剩余空间：$(disk_free_mb "$HOME") MB\n\n开始安装？" || return

  say "开始安装 $name"
  case "$kind" in
    node)   inst_node   "$name" "$dir" "$repos" ;;
    py)     inst_py     "$name" "$dir" "$repos" "$(f "$line" 8)" ;;
    go)     inst_go     "$name" "$dir" "$repos" ;;
    gobuild) inst_gobuild "$name" "$dir" "$repos" ;;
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
  msg "安装完成" "已安装：$name\n目录：~/$dir\n协议端：$pname\n\n接入方法：\n$ptip\n\n使用教程：~/$dir/使用教程.txt（菜单里选 7 也能看）\n启动：菜单里选它 → 启动，或直接 bash ~/$dir/start.sh\n\n下次要进菜单：直接输 hzab（等同 botm）"
  if [ "$AUTO" = 1 ]; then
    # 非交互：给了 QQ 号就顺带把协议端配置写好，然后收工
    case "$name" in
      go-cqhttp)     [ -n "${BOTM_QQ:-}" ] && proto_gocq ;;
      Lagrange*)     [ -n "${BOTM_QQ:-}" ] && proto_lagrange ;;
    esac
    return 0
  fi
  if confirm "接协议端" "现在就给它接 QQ / 其他平台吗？\n之后也能从主菜单选 p 进入"; then
    proto_menu
  fi
  return 0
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
 （start.sh 会顺手把 redis 拉起来，没有 redis 这步会直接报错退出）
 看到这两行算起来了：
    启动 HTTP 服务器 http://[::]:2536
    加载监听事件[5个]
 最关键的是这一行，它告诉你协议端该往哪连：
    连接地址：ws://localhost/[GSUIDCore,OPQBot,ComWeChat,OneBotv11]
 其中 OneBotv11 就是你手机端常用的那个，完整地址是
    ws://127.0.0.1:2536/OneBotv11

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
 start.sh 会先确保 redis 在跑（没装会自动拉起），
 看到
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

第 2 步：确认 redis
 一般不用手动管：start.sh 启动时会自动检测并拉起 redis。
 想手动确认：
    redis-cli ping      （回 PONG 就是好的）
 真的没起来再执行：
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
 2) 提示 node 版本过低：需要 Node 18 以上，用 {PKGCMD} nodejs 升级（太旧时脚本会自动装官方 LTS）
EOF
;;

Zhenxun)
cat > "$f" <<'EOF'
========================================
 使用教程（Zhenxun 绪山真寻 Bot）
========================================
注意：它必须配 PostgreSQL，纯手机端比较吃资源，能跑但慢；Python 需 3.10+。

第 1 步：装 PostgreSQL
    {PKGCMD} postgresql
    mkdir -p {PGDATA}
    initdb -D {PGDATA}
    pg_ctl -D {PGDATA} start
    createuser -s zhenxun
    createdb -O zhenxun zhenxun
 （Windows/MSYS2 没有 postgres 包，请用官方安装包，或改用 MySQL 驱动）

第 2 步：配置环境文件（文件名是 .env.dev，不是 .env）
    cd ~/{DIR}
    cp .env.example .env.dev
    nano .env.dev
 （第一次 bash start.sh 时启动器也会自动从 .env.example 生成 .env.dev，已有就不用再 cp）
 需要改的关键项：
    SUPERUSERS=["你的QQ号"]
    DRIVER=~fastapi+~httpx+~websockets
    HOST=127.0.0.1
    PORT=8080
    DB_URL = "postgresql://zhenxun:密码@127.0.0.1:5432/zhenxun"
 （DB_URL 是一整条连接串：用户名:密码@主机:端口/库名；没设密码就去掉冒号和密码段）
 （改 .env 不生效：启动器只读 .env.dev，而 .env.dev 自带的 DB_URL="" 会盖掉 .env 里的值）

第 3 步：启动
    bash start.sh
 等价于：
    .venv/bin/python -m zhenxun.cli
 首次启动会自动建表，看到「Running on http://127.0.0.1:8080」即成功。

第 4 步：接入 QQ
 它需要 OneBot 协议端（go-cqhttp 或 Lagrange），
 协议端按 OneBot v11 反向 WS / 正向 WS 对应到 8080 端口，具体看协议端配置。

第 5 步：验证
 私聊发 帮助，有回复即通。

常见问题
 1) 报 asyncpg 连接失败：确认 pg_ctl start 已执行，且 .env.dev 里 DB_URL 的账号密码对
 2) 报 playwright 缺浏览器：进 .venv 执行 python -m playwright install chromium（很占空间）
 3) 启动提示模块找不到：依赖没装全，回菜单选 3 更新依赖，或手动 .venv/bin/pip install -e .
EOF
;;

LittlePaimon)
cat > "$f" <<'EOF'
========================================
 使用教程（LittlePaimon 小派蒙 · NoneBot2 机器人）
========================================
注意：它是独立运行的 NoneBot2 机器人，不是插件，不能塞进别的 Bot 的 plugins 目录；
      装好后还要另接一个 OneBot 协议端（go-cqhttp / Lagrange）才能登录 QQ。

第 1 步：确认环境
    cd ~/{DIR}
    .venv/bin/python -V
 要 3.10 或 3.11：它的依赖锁死在 numpy 1.24 / pillow 9.5 / shapely 1.x，
 在 Python 3.12 上连轮子都编不出来。脚本会自动挑 python3.11 / python3.10 建 venv；
 系统里一个都没有就先装（apt install python3.11 python3.11-venv）再重装本 Bot。

第 2 步：配置 .env.prod
    nano .env.prod
 （根目录的 .env 只有一行 ENVIRONMENT=prod，别动；真正生效的是 .env.prod）
 需要改的关键项：
    SUPERUSERS=["你的QQ号"]
    HOST=0.0.0.0
    PORT=13579
    NICKNAME=["派蒙", "bot"]
 （端口 13579 是 NoneBot 监听口，协议端要对上这个端口）

第 3 步：启动
    bash start.sh
 等价于：
    .venv/bin/python bot.py
 看到 NoneBot 监听 13579 即本体起来了。

第 4 步：接入 QQ
 用菜单 p 装 go-cqhttp / Lagrange，按 OneBot v11 接到 13579。

第 5 步：验证
 群里 @机器人 发帮助，能看到「原神」相关菜单即通；部分功能需要米游社 Cookie，按提示绑定。

常见问题
 1) 启动报模块找不到：依赖没装全，回菜单选 3 更新依赖
 2) 功能报错但没有菜单：进 .venv 重装依赖后重启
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

ZeroBot-Plugin)
cat > "$f" <<'EOF'
========================================
 使用教程（ZeroBot-Plugin 成品 Bot）
========================================
它是 ZeroBot 的插件全家桶，自带 main.go，编译完就是一个能跑的 Bot，
不用自己写入口（跟菜单第 7 项那个纯框架不同）。

第 1 步：确认编译产物
    cd ~/{DIR}
    ls -l bot
 有 bot 这个可执行文件就说明编译成功了。

第 2 步：先起协议端
 菜单按 p → 1) go-cqhttp，脚本会写好配置并让它监听 ws://127.0.0.1:6700
 （ZeroBot 系默认连 6700，不是 Yunzai 的 2536，别搞混）

第 3 步：启动
    bash start.sh
 看到「已连接 ws://127.0.0.1:6700」即接入成功。

第 4 步：验证
 群里发 /ping 或 @机器人 说句话，有回复即通。

第 5 步：配置
 首次运行会生成配置文件（在 ~/{DIR}/data 或 config 下），
 里面填你的主号 QQ（SuperUsers），否则管理指令不可用。

常见问题
 1) 编译报 go 版本过低：{PKGCMD} go 升级到 1.22+
 2) 连不上 6700：先启动 go-cqhttp，再看它日志里 ws 端口
 3) 想换插件：编辑 ~/{DIR}/main.go 里的 import 列表，重新 bash start.sh
EOF
;;

go-cqhttp)
cat > "$f" <<'EOF'
========================================
 使用教程（go-cqhttp 协议端）
========================================
它是「协议端」：负责登录 QQ、收发消息，自己不聊天，
要把消息转给 Bot（TRSS-Yunzai 等）才算接通。

★ 注意：不要运行 ./go-cqhttp 选「快速创建」向导。
  菜单 p 会直接写好标准配置，向导反而会把配置写乱。

第 1 步：先把 Bot 起起来
 回脚本主菜单，选你的 Bot（如 1 TRSS-Yunzai）→ 1 前台启动
 看到这行再继续：
   启动 HTTP 服务器 http://[::]:2536

第 2 步：让脚本写配置
 主菜单按 p → 1) go-cqhttp → 输入机器人 QQ 号
 生成的 ~/{DIR}/config.yml 关键一行是：
   universal: ws://127.0.0.1:2536/OneBotv11
 这是「反向 WS」地址，协议端主动去连 Bot，
 不要改成 6700 / 5700（那是 ZeroBot 系的老习惯）。

第 3 步：启动并登录
    cd ~/{DIR}
    ./go-cqhttp
 终端出二维码用手机 QQ 扫；看到
   「已连接至服务器」和「反向 WS 已连接」
 说明登录和接入一步到位。

第 4 步：验证
 在群里 @机器人 发 #帮助，有菜单即全链路通。

第 5 步：长期运行（可选）
 回 Bot 管理菜单 → 2 后台启动，或 8 装成 systemd 服务。

常见问题
 1) 一直重连：Bot 没起来，或 Bot 端口不是 2536
 2) 登录提示版本过低：go-cqhttp 已归档停更，改用 Lagrange（需 proot）
 3) 扫码一直转圈：关掉 VPN / 代理再试，风控多半和 IP 有关
 4) 想换端口：只改 config.yml 的 universal 一行，
    Bot 侧的 2536 不要动（那是 TRSS-Yunzai 的默认监听端口）
EOF
;;

Lagrange.OneBot)
cat > "$f" <<'EOF'
========================================
 使用教程（Lagrange.OneBot 协议端）
========================================
它是 .NET 自包含程序，依赖 glibc：
纯 Termux 里直接跑会报 not found / cannot execute，
要在 proot 容器（ZeroTermux 里的 Ubuntu / Arch 都行）中运行。

第 1 步：先确认能执行
    cd ~/{DIR}
    ./Lagrange.OneBot --help
 报 not found 或 cannot execute → 换进 proot 容器再继续。

第 2 步：配置已由脚本写好
 主菜单按 p → 2) Lagrange.OneBot 可重新生成一份。
 文件：~/{DIR}/appsettings.json
 关键段（协议端反向连 Bot，不是等 Bot 来连你）：
   "Type": "ReverseWebSocket",
   "Host": "127.0.0.1", "Port": 2536, "Suffix": "/OneBotv11"
 把 Account.Uin 改成机器人 QQ 号，QrCode.Console 保持 true。

第 3 步：启动并登录
    ./Lagrange.OneBot
 终端出现二维码 → 手机 QQ 扫码。

第 4 步：验证
 群里 @机器人 发 #帮助，有回复即通。

第 5 步：长期运行（可选）
 服务器上用 Bot 管理菜单 → 8 装成 systemd 服务；
 手机端用菜单 → 2 后台启动。

常见问题
 1) 权限不足：chmod +x Lagrange.OneBot
 2) 缺 libicu：容器内 pacman -S icu 或 apt install libicu
 3) 二维码不显示：把 QrCode.Console 改成 true
 4) 连 2536 失败：先确认 Bot 已经启动并在监听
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
  # 平台相关占位符：每条教程都按当前机器的真实命令生成
  local pkgcmd=""
  case "$PKG" in
    pkg)         pkgcmd="pkg install -y" ;;
    apt|apt-get) pkgcmd="$SUDO apt install -y" ;;
    dnf|yum)     pkgcmd="$SUDO $PKG install -y" ;;
    pacman)      pkgcmd="$SUDO pacman -S --needed" ;;
    apk)         pkgcmd="$SUDO apk add" ;;
    zypper)      pkgcmd="$SUDO zypper install -y" ;;
    brew)        pkgcmd="brew install" ;;
  esac
  [ -n "$pkgcmd" ] || pkgcmd="# 这台机器没有包管理器，请手动安装依赖"
  "${SEDI[@]}" -e "s#{DIR}#$1#g" \
               -e "s#{PKGCMD}#$pkgcmd#g" \
               -e "s#{PREFIX}#$HOME#g" \
               -e "s#{PGDATA}#$HOME/pgdata#g" "$f" 2>/dev/null

  local _svcline="${SERVICE:-本机没有 systemd，可用 tmux / nohup 常驻}" _mobile=""
  if [ "$OS" = termux ]; then
    _svcline="Android 无 systemd：用菜单 2 后台启动；开机自启用菜单 8（Termux:Boot）"
    _mobile="
 手机保活  ：1) 通知栏点 Acquire wakelock 2) 电池优化里把 Termux 设为「不受限制」
             3) 从最近任务里划掉 Termux 会杀进程，别划 4) Android 12+ 开发者选项关掉「子进程限制」"
  fi
  cat >> "$f" <<EOF

----------------------------------------
 本机信息（由脚本自动填写）
----------------------------------------
 系统      ：$OSNAME
 架构      ：$ARCH
 包管理器  ：${pkgcmd#\# }
 Bot 目录  ：$dir
 启动命令  ：cd $dir && bash start.sh
 服务化    ：$_svcline
 安装器    ：~/.bots/installer.sh（命令 hzab，等价 botm）
 安装日志  ：$LOG$_mobile
EOF
  ok "使用教程：~/$1/使用教程.txt"
}

# 让 hzab 真的能敲出来：~/.local/bin 这类目录默认不在 PATH 里
ensure_path_env(){
  [ "$DRYRUN" = 1 ] && return 0
  case ":$PATH:" in *":$CMDPATH:"*) return 0 ;; esac
  local rc line
  line="export PATH=\"$CMDPATH:\$PATH\"  # hzab"
  # 登录 shell 可能只读 .profile，交互式 shell 读 .bashrc/.zshrc；三处都补，避免新终端找不到命令
  for rc in "$HOME/.bashrc" "$HOME/.zshrc" "$HOME/.profile"; do
    [ -f "$rc" ] || continue
    [ -w "$rc" ] || continue
    grep -qF '# hzab' "$rc" 2>/dev/null && continue
    printf '\n%s\n' "$line" >> "$rc" 2>/dev/null && ok "已把 $CMDPATH 写进 $rc（重开终端生效）"
  done
  # 当前这次运行立即生效
  PATH="$CMDPATH:$PATH"; export PATH
}

# Windows/MSYS2 / WSL：在桌面生成命令快捷方式；类 Unix 跳过，任何失败都不阻断安装
make_shortcut(){
  [ "$DRYRUN" = 1 ] && return 0
  local target args pwsh ps
  case "$OS" in
    msys)
      target="$(command -v bash 2>/dev/null)"
      args="-lc \"$CMDNAME\""
      ;;
    *)
      case "$OSNAME" in *WSL*|*wsl*) ;; *) return 0 ;; esac
      target="$(command -v wsl.exe 2>/dev/null || echo /mnt/c/Windows/System32/wsl.exe)"
      args="-e bash -lc \"$CMDNAME\""
      ;;
  esac
  [ -n "$target" ] || return 0
  # 命令名白名单，避免环境变量注入 PowerShell 命令行
  case "$CMDNAME" in *[!A-Za-z0-9_-]*) return 0 ;; esac
  if command -v cygpath >/dev/null 2>&1; then target="$(cygpath -w "$target" 2>/dev/null || echo "$target")"; fi
  pwsh="$(command -v pwsh 2>/dev/null || command -v powershell.exe 2>/dev/null || command -v powershell 2>/dev/null)"
  [ -n "$pwsh" ] || return 0
  ps="\$w=New-Object -ComObject WScript.Shell; \$d=[Environment]::GetFolderPath('Desktop'); \$s=\$w.CreateShortcut(\"\$d\\$CMDNAME.lnk\"); \$s.TargetPath='$target'; \$s.Arguments='$args'; \$s.Save()"
  "$pwsh" -NoProfile -Command "$ps" >/dev/null 2>&1 && ok "已生成桌面快捷方式：$CMDNAME" || true
}

write_launcher(){
  [ "$DRYRUN" = 1 ] && return 0
  persist_self
  local target="$SELFCOPY"
  [ -f "$target" ] || target="$SELF"
  mkdir -p "$CMDPATH" 2>/dev/null
  local n
  for n in $CMDALIASES; do
    printf '%s\nexec bash "%s" "$@"\n' "$(bash_shebang)" "$target" > "$CMDPATH/$n" 2>/dev/null
    chmod +x "$CMDPATH/$n" 2>/dev/null
  done
  ensure_path_env
  make_shortcut
}


#------------------------------------------------------------
#  Termux / ZeroTermux：没有 systemd，开机自启用 Termux:Boot 插件做
#    原理：装了 Termux:Boot 并打开一次后，系统开机/重启后会执行 ~/.termux/boot/*.sh
#------------------------------------------------------------
termux_boot_service(){
  local name="$1" dir="$2" dr f
  [ -f "$dir/run.sh" ] || { warn "没有 run.sh，先重新安装这个 Bot"; return 1; }
  dr="${dir##*/}"
  f="$HOME/.termux/boot/bot-$(printf '%s' "$dr" | tr '[:upper:]' '[:lower:]').sh"
  confirm "Termux 开机自启" "写入 $f\n开机后自动：申请唤醒锁 → 启动 $name\n\n前置：安装 Termux:Boot（F-Droid 免费）并打开一次\n继续？" || return 0
  if [ "$DRYRUN" = 1 ]; then
    printf '%s   [模拟] 写 %s%s\n' "$D" "$f" "$O" >&2; return 0
  fi
  mkdir -p "$HOME/.termux/boot" || { warn "建不了 ~/.termux/boot"; return 1; }
  {
    bash_shebang
    printf '# %s 开机自启（bot-install.sh 生成，删掉本文件即取消）\n' "$name"
    printf 'termux-wake-lock 2>/dev/null\n'
    printf 'sleep 8\n'
    printf 'mkdir -p "%s"\n' "$BASE"
    printf 'cd "%s" && nohup bash "%s/run.sh" >> "%s/%s.out" 2>&1 < /dev/null &\n' "$dir" "$dir" "$BASE" "$dr"
  } > "$f"
  chmod +x "$f" 2>/dev/null
  ok "已写入 $f"
  msg "Termux 开机自启" "1) 装 Termux:Boot（F-Droid 可下）并打开一次\n   打开只是让它拿到自启权限，没有界面\n2) 之后重启手机，会自动拉起 $name（日志：~/.bots/$dr.out）\n3) 部分国产系统还要在「设置 → 应用 → 自启动 / 电池」里放行 Termux\n\n取消自启：删掉 $f 即可\n注意：Android 12+ 若出现后台被系统杀，去开发者选项关掉「子进程限制」"
}

#------------------------------------------------------------
#  Linux 服务器：装成 systemd 服务（开机自启、崩溃自动拉起）
#------------------------------------------------------------
install_service(){
  local name="$1" dir="$2" slug unit
  if [ "$OS" = termux ]; then
    termux_boot_service "$name" "$dir"; return
  fi
  if [ "$SERVICE" != systemd ]; then
    msg "当前环境不支持" "没有检测到 systemd（$OSNAME）。\n服务器上临时跑用菜单 2 后台启动；长期跑建议用 tmux。"
    return
  fi
  [ -f "$dir/run.sh" ] || { warn "没有 run.sh，先重新安装这个 Bot"; return; }
  if [ "$(id -u 2>/dev/null)" != "0" ] && [ -z "$SUDO" ]; then
    warn "当前不是 root 且没有 sudo，写不了 /etc/systemd/system。请用 root 运行，或先装 sudo"
    return
  fi
  slug=$(printf '%s' "${dir#"$HOME/"}" | tr '/' '-' | tr '[:upper:]' '[:lower:]')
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
Environment=PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:$NODE_DIR/bin:$HOME/.local/bin
ExecStart=/bin/bash -lc "exec bash '$dir/run.sh'"
Restart=always
RestartSec=5
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF
  $SUDO systemctl daemon-reload
  $SUDO systemctl enable --now "bot-$slug"
  ok "已安装并启动：bot-$slug"
  msg "系统服务" "服务名：bot-$slug\n状态：systemctl status bot-$slug\n日志：journalctl -u bot-$slug -f\n停止：systemctl stop bot-$slug\n卸载：systemctl disable --now bot-$slug && rm $unit"
}

# 菜单里的"后台启动"（非 msys、没有 tmux 或 tmux 没起来时走这里）：
# 与 svc_start 同一套脱手方式（setsid 优先，缺 setsid 用 nohup），关终端/切后台不会断；
# Termux 上给出手机端保活提示
menu_bg_start(){
  local dir="$1" dr="$2" pid
  mkdir -p "$BASE"
  [ -s "$BASE/$dr.out" ] && mv -f "$BASE/$dr.out" "$BASE/$dr.out.1" 2>/dev/null
  svc_launch "$dr"
  await_up "$dr" 12 >&2 || true
  pid=$(bot_pid "$dr")
  # run.sh 里 exec 换掉了进程名又没写 .run.pid 时（Termux 上常见），按 2536 端口反查兜底
  if [ -z "$pid" ]; then
    local _p=""; _p=$(pid_by_port "$PROTO_API_PORT" 2>/dev/null)
    pid_owned_by "$_p" "$dr" && pid="$_p"
  fi
  if [ "$OS" = termux ]; then
    msg "后台启动" "已后台运行（PID ${pid:-?}）\n输出：$BASE/$dr.out\n停止：$CMDNAME stop $dr\n\n手机保活：\n 1) 下拉通知栏点 Termux 的 Acquire wakelock\n 2) 系统设置 → 应用 → Termux → 电池 → 选「不受限制」\n 3) 从最近任务里划掉 Termux 会杀掉进程，退出请用返回键\n 4) 想开机自启：装 Termux:Boot 后回菜单选 8"
  else
    msg "后台启动" "已后台运行（PID ${pid:-?}）\n输出：$BASE/$dr.out\n停止：$CMDNAME stop $dr"
  fi
}

#------------------------------------------------------------
#  已装 Bot 的操作菜单
#------------------------------------------------------------
bot_menu(){
  local name="$1" dir="$HOME/$2" kind="$3"
  local act svc_item="装成系统服务（Linux 服务器）"
  [ "$OS" = termux ] && svc_item="开机自启（Termux:Boot / 手机后台）"
  while true; do
    act=$(menu "$name" "目录：$dir" \
      1 "前台启动（Ctrl+C 退出）" \
      2 "后台启动（关掉终端也继续跑）" \
      3 "更新代码与依赖" \
      4 "查看运行输出" \
      5 "协议端管理（接 QQ / 多平台）" \
      6 "查看启动脚本" \
      7 "查看使用教程" \
      8 "$svc_item" \
      s "实时状态（进程 / 端口 / 内存 / 最后输出）" \
      b "备份这个 Bot（配置 / 数据打包）" \
      9 "重新安装（拉最新代码、重装依赖）" \
      d "删除这个 Bot" \
      0 "返回上级") || return
    case "$act" in
      0|"") return ;;
      1) if [ -f "$dir/start.sh" ]; then
           cls; bash "$dir/start.sh"
         else
           warn "没有 start.sh，先重新安装"
         fi ;;
      2) if [ -f "$dir/start.sh" ]; then
           if [ "$OS" = msys ] && command -v cygpath >/dev/null 2>&1; then
             wdir=$(cygpath -w "$dir")
             printf 'Set sh = CreateObject("WScript.Shell")\r\nsh.CurrentDirectory = "%s"\r\nsh.Run "bash run.sh", 1, False\r\n' "$wdir" > "$dir/后台启动.vbs"
             cmd //c start "" "$(cygpath -w "$dir/后台启动.vbs")" >/dev/null 2>&1 \
               && msg "后台启动" "已在新窗口启动（关闭本终端不影响）\n下次可双击 ~/$2/后台启动.vbs" \
               || { nohup bash "$dir/run.sh" > "$BASE/$2.out" 2>&1 & msg "后台启动" "已后台运行\n输出：$BASE/$2.out"; }
           elif command -v tmux >/dev/null 2>&1; then
             tmux kill-session -t bot 2>/dev/null
             if tmux new -d -s bot "bash '$dir/run.sh'" 2>/dev/null && tmux has-session -t bot 2>/dev/null; then
               msg "后台启动" "已在 tmux 会话 bot 运行\n查看：tmux attach -t bot\n停止：tmux kill-session -t bot"
             else
               warn "tmux 会话没起来，改用后台常驻"
               menu_bg_start "$dir" "$2"
             fi
           else
             menu_bg_start "$dir" "$2"
           fi
         else warn "没有 start.sh"; fi ;;
      3) if do_update "$2"; then
           msg "更新完成" "代码与依赖都已是最新\n原来在运行的话已经自动重启"
         fi ;;
      4) if [ -f "$BASE/$2.out" ]; then
           cls; tail -n 60 "$BASE/$2.out"; printf '\n%s按回车返回%s' "$Y" "$O"; read -r _
         elif command -v tmux >/dev/null 2>&1 && tmux has-session -t bot 2>/dev/null; then
           cls; tmux capture-pane -p -t bot -S -60; printf '\n%s按回车返回%s' "$Y" "$O"; read -r _
         else warn "暂无输出，可能还没启动过" ; fi ;;
      s|S) do_status "" "$2" ;;
      b|B) if backup_bot "$2"; then msg "备份完成" "存放在 $(disp "$(bdir)")\n恢复：$CMDNAME --restore $2"; fi ;;
      5) proto_menu ;;
      6) if [ -f "$dir/start.sh" ]; then cls; cat "$dir/start.sh"; printf '\n%s按回车返回%s' "$Y" "$O"; read -r _
         else warn "还没有 start.sh"; fi ;;
      7) if [ -f "$dir/使用教程.txt" ]; then
           cls; cat "$dir/使用教程.txt"; printf '\n%s按回车返回%s' "$Y" "$O"; read -r _
         else warn "还没有教程文件，重新安装可生成"; fi ;;
      8) install_service "$name" "$dir" ;;
      9) local rl="" r
         for r in "${BOTS[@]}"; do
           [ "$(f "$r" 4)" = "$2" ] && { rl="$r"; break; }
         done
         if [ -n "$rl" ]; then
           ph_clear "$2"
           local _of="${BOTM_FRESH:-0}"
           BOTM_FRESH=1; do_install "$rl"; BOTM_FRESH="$_of"
         else warn "清单里找不到 $name，无法重装"; fi ;;
      d|D) if confirm "删除 $name" "将删除目录 $dir\n不可恢复，确定？"; then
           rm_bot_dir "$2" && ok "已删除"; return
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
    END { if (!d) print k ": " v }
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
 · 接 Yunzai 系（TRSS/Miao/Yunzai-Bot）：反向 WS
   ws-reverse: universal: ws://127.0.0.1:2536/OneBotv11
 · 接 ZeroBot / ZeroBot-Plugin：正向 WS 服务端
   ws: host 127.0.0.1, port 6700
 脚本会按已安装的 Bot 家族自动选对应写法，不要混填。

第 3 步：启动
   cd ~/go-cqhttp
   ./go-cqhttp
 首次会提示登录，按提示扫码或输密码。
 反向 WS 看到「已连接至服务器 / 反向 WS 已连接」；
 正向 WS 看到「监听 0.0.0.0:6700」即成功。

第 4 步：验证
 在群里 @机器人 发 #帮助，有菜单就是全链路通了。

常见问题
 1) 一直重连：Bot 没起来，或端口/模式（正向/反向）对不上
 2) 登录提示版本过低：go-cqhttp 维护趋缓，连接不稳可换 Lagrange（需 proot）
 3) 二维码刷不出来：关掉代理再试
 4) 日志出现「当前协议不支持二维码登录，请配置账号密码登录」后直接退出：
    这个版本的 go-cqhttp 空密码不再支持扫码。把 QQ 密码填进
    ~/go-cqhttp/config.yml 的 account.password（保留双引号），保存后重新启动；
    不想填密码就用 Lagrange.OneBot（在协议端管理里选第 2 项）。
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
  local dir="$HOME/go-cqhttp" qq pass cfg zb=0 yz=0 d
  [ -d "$HOME/ZeroBot" ] || [ -d "$HOME/ZeroBot-Plugin" ] && zb=1
  for d in TRSS-Yunzai Miao-Yunzai Yunzai-Bot Adachi-BOT; do [ -d "$HOME/$d" ] && yz=1; done
  [ "$yz" = 0 ] && [ "$zb" = 0 ] && yz=1   # 一个都没装就按最常见的 Yunzai 反向写
  [ -d "$dir" ] || { warn "还没装 go-cqhttp，回主菜单选第 8 项"; return 1; }
  qq="${BOTM_QQ:-}"
  [ -n "$qq" ] || qq=$(ask "机器人 QQ 号" "机器人 QQ 号（纯数字）：")
  printf '%s' "$qq" | grep -Eq '^[0-9]{5,12}$' || { warn "QQ 号格式不对：$qq"; return 1; }
  pass="${BOTM_PROTOPASS:-}"
  [ "$AUTO" = 1 ] || [ -n "$pass" ] || pass=$(ask "密码（可留空）" "QQ 密码，留空则启动后扫码登录：")
  cfg="$dir/config.yml"
  if [ -f "$cfg" ] && ! confirm "覆盖配置" "$cfg 已存在，会覆盖成新的，继续？"; then return 0; fi
  if [ "$DRYRUN" = 1 ]; then
    [ "$yz" = 1 ] && printf '%s  [模拟] 写 %s，反向连 ws://127.0.0.1:%s%s%s\n' "$D" "$cfg" "$PROTO_API_PORT" "$PROTO_API_PATH" "$O" >&2
    [ "$zb" = 1 ] && printf '%s  [模拟] 写 %s，正向 WS 服务端 127.0.0.1:6700（ZeroBot 系）%s\n' "$D" "$cfg" "$O" >&2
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
EOF
    # 两边都装了就同时开：gocq 的 servers 是列表，反向 + 正向可以共存
    if [ "$yz" = 1 ]; then cat >> "$cfg" <<EOF
  - ws-reverse:
      universal: ws://127.0.0.1:$PROTO_API_PORT$PROTO_API_PATH
      reconnect-interval: 3000
EOF
    fi
    if [ "$zb" = 1 ]; then cat >> "$cfg" <<EOF
  - ws:
      host: 127.0.0.1
      port: 6700
      reconnect-interval: 3000
EOF
    fi
    if [ "$yz" = 1 ] && [ "$zb" = 1 ]; then
      ok "已写 $cfg（反向 $PROTO_API_PORT 给 Yunzai 系 + 正向 6700 给 ZeroBot 系）"
    elif [ "$zb" = 1 ]; then
      ok "已写 $cfg（正向 WS 服务端 6700，给 ZeroBot 系连接）"
    else
      ok "已写 $cfg"
    fi
  fi
  proto_guide gocq
  local _login_hint=""
  # 实测 go-cqhttp v1.2.0：密码留空时会报「当前协议不支持二维码登录」然后直接退出，
  # 所以空密码时提前把补救办法说清楚，别让用户对着秒退的窗口发懵
  case "$pass" in
    '') _login_hint="\n注意：密码留空时若日志出现「当前协议不支持二维码登录」，\n把 QQ 密码填进 $cfg 的 password（保留引号）再启动，或改用 Lagrange.OneBot" ;;
  esac
  if [ "$yz" = 1 ] && [ "$zb" = 1 ]; then
    msg "下一步" "1) 先启动 Yunzai 系 Bot（TRSS-Yunzai → 前台启动）\n2) 再 cd ~/go-cqhttp && ./go-cqhttp\n3) 扫码登录：反向 2536 与正向 6700 会同时生效${_login_hint}\n\n教程：$BASE/协议端-gocq-教程.txt"
  elif [ "$zb" = 1 ]; then
    msg "下一步" "1) 先启动 ZeroBot / ZeroBot-Plugin\n2) 再 cd ~/go-cqhttp && ./go-cqhttp\n3) 扫码登录，看到正向 WS 监听 6700 即接上${_login_hint}\n\n教程：$BASE/协议端-gocq-教程.txt"
  else
    msg "下一步" "1) 先把 Bot 起起来（TRSS-Yunzai → 前台启动）\n2) 再 cd ~/go-cqhttp && ./go-cqhttp\n3) 扫码登录${_login_hint}\n\n教程：$BASE/协议端-gocq-教程.txt"
  fi
}

proto_lagrange(){
  local dir="$HOME/Lagrange" f
  [ -d "$dir" ] || { warn "还没装 Lagrange，回主菜单选第 9 项"; return 1; }
  f="$dir/appsettings.json"
  if [ -f "$f" ] && ! confirm "覆盖配置" "$f 已存在，会覆盖，继续？"; then return 0; fi
  if [ "$DRYRUN" = 1 ]; then
    printf '%s  [模拟] 写 %s%s\n' "$D" "$f" "$O" >&2
  else
    lqq="${BOTM_QQ:-}"; printf '%s' "$lqq" | grep -Eq '^[0-9]{5,12}$' || lqq=0
    cat > "$f" <<EOF
{
  "Logging": { "LogLevel": { "Default": "Information" } },
  "Account": { "Uin": $lqq, "Password": "${BOTM_PROTOPASS:-}", "Protocol": "Linux" },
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
  local hb code _l _dr _inst=""
  for _l in "${BOTS[@]}"; do
    _dr=$(f "$_l" 4); [ -d "$HOME/$_dr" ] && _inst="$_inst${_inst:+、}$_dr"
  done
  hb=$(proto_host) || hb="${_inst:-（未装 Bot）}"
  printf '  已装 Bot ：%s\n' "$hb"
  code=$(curl -s -o /dev/null -m 3 -w '%{http_code}' "http://127.0.0.1:$PROTO_API_PORT$PROTO_API_PATH" 2>/dev/null)
  if [ -n "$code" ] && [ "$code" != "000" ]; then
    printf '  反向端口 ：%s✔ %s 在监听（HTTP %s，Yunzai 系 OneBotv11 接口）%s\n' "$G" "$PROTO_API_PORT" "$code" "$O"
  else
    printf '  反向端口 ：%s✘ %s 无响应（只有 Yunzai 系 Bot 会听这个口；ZeroBot 系看下面的 6700）%s\n' "$R" "$PROTO_API_PORT" "$O"
  fi
  if port_open 6700; then
    printf '  正向端口 ：%s✔ 6700 在监听（ZeroBot 系从这接）%s\n' "$G" "$O"
  else
    printf '  正向端口 ：%s- 6700 未监听（只在 go-cqhttp 写了正向 WS 且已登录后才会有）%s\n' "$D" "$O"
  fi
  if command -v pgrep >/dev/null 2>&1 && pgrep -x go-cqhttp >/dev/null 2>&1; then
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
#------------------------------------------------------------
#  实时状态：进程 / 端口 / 内存 / 最后一行输出
#  参数：watch 循环刷新；第二个参数只显示某个目录
#------------------------------------------------------------
#------------------------------------------------------------
#  环境自检：一条命令把所有可能"装不上/起不来"的原因列出来
#------------------------------------------------------------
_ver(){ command -v "$1" >/dev/null 2>&1 && "$2" 2>/dev/null | head -n1 | cut -c1-24 || printf ''; }

do_doctor(){
  local free mem_av mem_tot i u code sp best="" tmpd l_ok l_bot port_occ port_cmd
  local nok=0 nwarn=0
  cls
  banner "环境自检 · $(date +%H:%M:%S)"
  printf '  %s检查结果都在下面，出问题把整段复制给作者即可定位%s\n\n' "$D" "$O" >&2

  # 系统
  printf '  %-6s %s%s%s · 内核 %s%s%s · %s%s%s\n' "系统" "$W" "${OSNAME:-?}" "$O" \
    "$D" "$(uname -r 2>/dev/null | cut -c1-20)" "$O" "$D" "${ARCH:-?}" "$O" >&2
  # 体检结果常被整段贴到群里或 issue 里：只报"有没有"，不打印本机路径
  printf '  %-6s PREFIX=%s HOME=%s\n' "" "${PREFIX:+有}${PREFIX:-无}" "~" >&2
  if [ "$OS" = termux ]; then
    printf '  %-6s Android %s · 唤醒锁 %s · 存储 %s · ss %s\n' "Termux" \
      "$( [ -x /system/bin/getprop ] && getprop ro.build.version.release 2>/dev/null || echo '?' )" \
      "$(command -v termux-wake-lock >/dev/null 2>&1 && echo 可用 || echo 缺)" \
      "$([ -d "$HOME/storage" ] && echo 已授权 || echo 未授权)" \
      "$(command -v ss >/dev/null 2>&1 && echo 有 || echo 无)" >&2
  fi

  # 资源：内存 / 磁盘
  mem_tot=$(awk '/MemTotal/{printf "%d", $2/1024}' /proc/meminfo 2>/dev/null)
  mem_av=$(awk '/MemAvailable/{printf "%d", $2/1024}' /proc/meminfo 2>/dev/null)
  [ -n "$mem_tot" ] || { mem_tot="?"; mem_av="?"; }
  free=$(disk_free_mb "$HOME")
  printf '  %-6s 内存 可用 %s / 共 %s MB\n' "资源" "$mem_av" "$mem_tot" >&2
  if [ "$free" -gt 0 ] && [ "$free" -lt 300 ]; then
    printf '  %-6s 磁盘 仅剩 %s MB %s✘ 太小，先清空间%s\n' "" "$free" "$R" "$O" >&2; nok=$((nok+1))
  elif [ "$free" -gt 0 ] && [ "$free" -lt 1500 ]; then
    printf '  %-6s 磁盘 剩余 %s MB %s▲ 建议清到 1.5 GB 以上%s\n' "" "$free" "$Y" "$O" >&2; nwarn=$((nwarn+1))
  else
    printf '  %-6s 磁盘 剩余 %s MB %s✔%s\n' "" "$free" "$G" "$O" >&2
  fi

  # 工具
  local tline="" t name cmd
  for t in "curl|curl --version" "git|git --version" "node|node -v" "pnpm|pnpm -v" \
           "python3|python3 -V" "go|go version" "redis|redis-server --version"; do
    name="${t%%|*}"; cmd="${t#*|}"
    if command -v "${cmd%% *}" >/dev/null 2>&1; then
      tline="$tline $name✔"; l_ok=$((l_ok+1))
    else
      tline="$tline $name✘"
    fi
  done
  printf '  %-6s%s\n' "工具" "$tline" >&2
  printf '  %-6s node %s / pnpm %s / git %s\n' "" "$(node -v 2>/dev/null || echo 无)" \
    "$(pnpm -v 2>/dev/null || echo 无)" "$(git --version 2>/dev/null | awk '{print $3}')" >&2

  # 端口
  if port_open "$PROTO_API_PORT"; then
    port_occ=$(pid_by_port "$PROTO_API_PORT")
    port_cmd=""
    [ -n "$port_occ" ] && port_cmd=$(ps -o args= -p "$port_occ" 2>/dev/null | cut -c1-40)
    printf '  %-6s %s 被占用（PID %s%s）%s\n' "端口" "$PROTO_API_PORT" "${port_occ:-未知}" \
      "${port_cmd:+ $port_cmd}" "" >&2
    l_bot=0
    for i in "${BOTS[@]}"; do
      [ "$(bot_pid "$(f "$i" 4)")" = "$port_occ" ] && l_bot=1
      pid_owned_by "$port_occ" "$(f "$i" 4)" && l_bot=1
    done
    if [ "$l_bot" = 0 ]; then
      printf '  %-6s %s▲ 占用它的不是本脚本装的 Bot，启动前先处理%s\n' "" "$Y" "$O" >&2
      nwarn=$((nwarn+1))
    fi
  else
    printf '  %-6s %s %s✔ 空闲%s\n' "端口" "$PROTO_API_PORT" "$G" "$O" >&2
  fi

  # 已装 Bot
  local cnt=0 blist="" st
  for i in "${BOTS[@]}"; do
    [ -d "$HOME/$(f "$i" 4)" ] || continue
    cnt=$((cnt+1))
    if [ -n "$(bot_pid "$(f "$i" 4)")" ]; then st="运行中"; else st="已停止"; fi
    blist="$blist $(f "$i" 2)($st)"
  done
  printf '  %-6s 已装 %s 个%s\n' "Bot" "$cnt" "${blist:+,$blist}" >&2

  # 网络：四个源并发测速
  tmpd="$BASE/.doc"; rm -rf "$tmpd"; mkdir -p "$tmpd" 2>/dev/null
  local n=0
  for u in "${MANIFEST_URLS[@]}"; do
    n=$((n+1))
    ( r=$(curl -o /dev/null -sL -m 6 --connect-timeout 4 -w '%{http_code} %{speed_download}' "$u" 2>/dev/null)
      printf '%s\n' "$r" > "$tmpd/$n.sp" ) &
  done
  wait
  local netline="" okcnt=0 host
  n=0
  for u in "${MANIFEST_URLS[@]}"; do
    n=$((n+1))
    case "$u" in
      *fastly.jsdelivr*) host="fastly" ;;
      *gcore.jsdelivr*) host="gcore" ;;
      *cdn.jsdelivr*)   host="cdn" ;;
      *gh-proxy*)      host="gh-proxy" ;;
      *)               host="raw" ;;
    esac
    code=""; sp=0
    read -r code sp < "$tmpd/$n.sp" 2>/dev/null || true
    case "$code" in
      200) okcnt=$((okcnt+1)); netline="$netline $host:$(( ${sp%%.*} / 1024 ))KB/s✔" ;;
      *)   netline="$netline $host:✘" ;;
    esac
  done
  rm -rf "$tmpd"
  printf '  %-6s%s\n' "网络" "$netline" >&2
  if [ "$okcnt" = 0 ]; then
    printf '  %-6s %s✘ 全部下载源不通：先解决网络/代理再装%s\n' "" "$R" "$O" >&2
    nok=$((nok+1))
  fi

  # 清单与日志
  printf '  %-6s 远程清单 %s 条（来源 %s）/ 内置 %s 条\n' "清单" "${#BOTS[@]}" \
    "${MANIFEST_SRC:-内置}" "${#DEFAULT_BOTS[@]}" >&2
  if [ -s "$LOG" ]; then
    printf '  %-6s %s（%s KB）最后一行：%s\n' "日志" "${LOG##*/}" \
      "$(( $(wc -c <"$LOG") / 1024 ))" "$(tail -n1 "$LOG" 2>/dev/null | cut -c1-46)" >&2
  else
    printf '  %-6s 还没有安装日志\n' "日志" >&2
  fi

  # 结论
  printf '\n' >&2
  if [ "$nok" -gt 0 ]; then
    printf '  %s✘ 发现 %s 个硬性问题，按上面的红字处理后重试%s\n' "$R" "$nok" "$O" >&2
  elif [ "$nwarn" -gt 0 ]; then
    printf '  %s✔ 可以装，但有 %s 项建议先处理（黄字）%s\n' "$G" "$nwarn" "$O" >&2
  else
    printf '  %s✔ 环境正常，直接 --install 即可%s\n' "$G" "$O" >&2
  fi
  printf '\n%s  按回车返回%s' "$Y" "$O" >&2
  read -r _ || true
}

#------------------------------------------------------------
#  一键增量更新：备份当前 commit → 拉新 → 重装依赖 → 失败自动回滚 → 原来在跑就重启
#------------------------------------------------------------
do_update(){
  local dr="$1" dir="$HOME/$1" kind="" nm="" l oldrev was_up=0 i rc=0
  lock_acquire || return 1
  dir="$HOME/$dr"
  nm="$dr"
  for i in "${BOTS[@]}"; do
    [ "$(f "$i" 4)" = "$dr" ] && { kind=$(f "$i" 3); nm=$(f "$i" 2); break; }
  done
  if [ ! -d "$dir/.git" ]; then
    printf '%s  %s 不是 git 仓库，没法增量更新；用 %s --install %s 重装%s\n' "$Y" "$nm" "$CMDNAME" "$dr" "$O" >&2
    return 1
  fi
  # 认不出进程（run.sh 里 exec 掉了）时，端口在听且属于本目录才算"在跑"
  if [ -n "$(bot_pid "$dr")" ]; then was_up=1
  elif port_open "$PROTO_API_PORT" && pid_owned_by "$(pid_by_port "$PROTO_API_PORT")" "$dr"; then was_up=1; fi
  oldrev=$(git -C "$dir" rev-parse HEAD 2>/dev/null)
  printf '%s  当前版本 %s%s\n' "$D" "$(cut -c1-8 <<<"${oldrev:-未知}")" "$O" >&2

  if ! step_net "拉取更新" git -C "$dir" fetch --depth 1 origin; then
    printf '%s  拉取失败，本地未改动%s\n' "$R" "$O" >&2
    return 1
  fi
  if ! step "切到最新代码" git -C "$dir" reset --hard FETCH_HEAD; then
    printf '%s  切换失败，回滚到 %s%s\n' "$R" "$(cut -c1-8 <<<"$oldrev")" "$O" >&2
    [ -n "$oldrev" ] && git -C "$dir" reset --hard "$oldrev" >/dev/null 2>&1
    return 1
  fi

  case "$kind" in
    node)
      ensure_node >&2 || true
      ensure_pnpm >&2 || true
      step_deps "更新依赖" pnpm_install "$dir" || rc=$? ;;
    py)
      if [ -x "$dir/.venv/bin/pip" ]; then
        _pippo=()
        [ -n "$CFG_PIP_INDEX" ] && _pippo=(-i "$CFG_PIP_INDEX")
        if [ -f "$dir/requirements.txt" ]; then
          step_deps "更新依赖" "$dir/.venv/bin/pip" install "${_pippo[@]}" -r "$dir/requirements.txt" || rc=$?
        else
          step_deps "更新依赖" "$dir/.venv/bin/pip" install "${_pippo[@]}" -e "$dir" || rc=$?
        fi
      fi ;;
    go)
      ( cd "$dir" && step_net "更新依赖" go mod download ) || rc=$? ;;
  esac

  if [ "$rc" != 0 ]; then
    printf '%s  依赖没装好，代码回滚到上一个版本（还能照常跑）%s\n' "$R" "$O" >&2
    [ -n "$oldrev" ] && git -C "$dir" reset --hard "$oldrev" >/dev/null 2>&1
    ( cd "$dir" && case "$kind" in
        node) pnpm_install "$dir" >/dev/null 2>&1 ;;
        py)   [ -x .venv/bin/pip ] && { [ -f requirements.txt ] && .venv/bin/pip install -r requirements.txt >/dev/null 2>&1; } ;;
      esac ) || true
    return 1
  fi

  printf '%s  ✔ %s 已更新到 %s%s\n' "$G" "$nm" "$(git -C "$dir" rev-parse --short HEAD 2>/dev/null)" "$O" >&2
  if [ "$was_up" = 1 ]; then
    printf '%s  原来在运行，自动重启生效%s\n' "$D" "$O" >&2
    svc_stop "$dr" >/dev/null 2>&1 || true
    svc_start "$dr"
  else
    printf '%s  启动：%s start %s%s\n' "$D" "$CMDNAME" "$dr" "$O" >&2
  fi
  return 0
}

do_status(){
  local mode="${1:-}" only="${2:-}" l nm dr pid st port rss last up _stp
  while true; do
    cls
    banner "运行状态 · $(date +%H:%M:%S)"
    printf '  %-16s %-6s %-8s %-14s %-9s %-5s %s\n' "NAME" "STATE" "PID" "PORTS" "UPTIME" "MEM" "LAST LINE" >&2
    printf '  %s─────────────────────────────────────────────────────────────────%s\n' "$D" "$O" >&2
    local any=0
    for l in "${BOTS[@]}"; do
      nm=$(f "$l" 2); dr=$(f "$l" 4)
      [ -n "$only" ] && [ "$dr" != "$only" ] && continue
      [ -d "$HOME/$dr" ] || continue
      any=1
      pid=$(bot_pid "$dr")
      # 端口反查只有在"2536 确实是这个目录的进程在听"时才采信，且协议端不监听 2536：
      # 否则会把这会儿正在听 2536 的别的 Bot 显示到已停的 Bot 头上
      if [ -z "$pid" ] && ! is_proto_bin "$dr" && port_open "$PROTO_API_PORT"; then
        _stp=$(pid_by_port "$PROTO_API_PORT")
        pid_owned_by "$_stp" "$dr" && pid="$_stp"
      fi
      if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
        st="${G}运行中${O}"
        up=$(ps -o etime= -p "$pid" 2>/dev/null | tr -d ' ')
        rss=$(ps -o rss= -p "$pid" 2>/dev/null | tr -d ' ')
        case "$rss" in
          ''|*[!0-9]*) rss="-" ;;
          *) if [ "$rss" -ge 1024 ]; then rss="$((rss/1024))M"; else rss="${rss}K"; fi ;;
        esac
        port=$(bot_ports "$dr")
        [ -n "$port" ] || port="-"
        [ -n "$up" ] || up="-"
      elif ! is_proto_bin "$dr" && port_open "$PROTO_API_PORT" && pid_owned_by "$(pid_by_port "$PROTO_API_PORT")" "$dr"; then
        st="${G}运行中${O}"; pid="端口"; port="$PROTO_API_PORT"; up="-"; rss="-"
      else
        st="${D}已停止${O}"; pid="-"; up="-"; port="-"; rss="-"
      fi
      last=$(tail -n 1 "$BASE/$dr.out" 2>/dev/null | tr -d '\r')
      [ -n "$last" ] || last="（还没输出）"
      printf '  %-16s %s %-8s %-14s %-9s %-5s %s%s%s\n' "$nm" "$st" "$pid" "$port" "$up" "$rss" "$D" "$last" "$O" >&2
    done
    [ "$any" = 1 ] || printf '  %s还没有装任何 Bot%s\n' "$D" "$O" >&2
    printf '\n  %sSTATE：运行中 / 已停止；PORTS 只算这个 Bot 自己的进程在听的（2536 是 OneBot 接口）%s\n' "$D" "$O" >&2
    if [ "$mode" = watch ]; then
      printf '\n%s  每 2 秒刷新 · 按任意键返回%s' "$D" "$O" >&2
      if [ ! -t 0 ]; then
        # 非交互（被脚本/管道调用）时不能死循环，刷 3 次就收
        _wd=$(( ${_wd:-0} + 1 ))
        [ "$_wd" -ge 3 ] && { printf '\n'; return 0; }
        sleep 2
      elif read -t 2 -rsn1 _ 2>/dev/null; then
        printf '\n'; return 0
      fi
    else
      printf '\n%s  按回车返回%s' "$Y" "$O" >&2
      read -r _ || true
      return 0
    fi
  done
}

# 跟看日志：不带参数看安装日志，带参数看某个 Bot 的运行输出
do_logs(){
  local d="${1:-}" f l nm dr
  if [ -n "$d" ]; then
    if [ ! -f "$BASE/$d.out" ]; then
      for l in "${BOTS[@]}"; do
        nm=$(f "$l" 2); dr=$(f "$l" 4)
        if [ "$d" = "$nm" ] || [ "$d" = "$dr" ]; then d="$dr"; break; fi
      done
    fi
    f="$BASE/$d.out"
  else
    f="$LOG"
  fi
  if [ ! -f "$f" ]; then
    printf '%s没有日志文件：%s%s\n' "$R" "$(disp "$f")" "$O"
    return 1
  fi
  cls
  if [ -t 1 ]; then
    printf '%s  实时日志 · %s（Ctrl+C 退出）%s\n\n' "$D" "$(disp "$f")" "$O"
    tail -n 40 -f "$f"
  else
    # 不是终端（被管道/脚本调用）时不挂住，直接给最后一段就走
    printf '%s  日志末尾（非终端环境，不跟随）：%s%s\n\n' "$D" "$(disp "$f")" "$O"
    tail -n 80 "$f"
  fi
}

do_check(){
  local _mode
  cls
  banner "环境自检 · $OSNAME"
  if [ "$_ui_color" = 0 ]; then _mode="纯文本（管道 / NO_COLOR）"
  elif [ "$_ui_256" = 1 ]; then _mode="256 色 · $BOTM_THEME 主题"
  else _mode="16 色 · $BOTM_THEME 主题"; fi
  printf '  界面模式 ：%s\n' "$_mode"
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
  printf '  python   ：%s\n' "$(python -V 2>&1 || python3 -V 2>&1 || echo 未安装)"
  printf '  磁盘可用 ：%s\n' "$(df -h "$HOME" 2>/dev/null | awk 'NR==2{print $4}')"
  printf '  日志     ：%s\n' "$LOG"
  printf '\n  关键命令 ：'
  for c in curl git node npm pnpm python3 go tmux redis-server; do
    command -v "$c" >/dev/null 2>&1 && printf '%s✔%s%s ' "$G" "$c" "$O" || printf '%s✘%s%s ' "$D" "$c" "$O"
  done
  printf '\n'
  nmaj=$(node_major)
  if [ -n "$nmaj" ]; then
    [ "$nmaj" -ge 18 ] 2>/dev/null && printf '  Node 判定：%s满足（v%s）%s\n' "$G" "$nmaj" "$O" \
      || printf '  Node 判定：%s偏低（v%s，Yunzai 需 ≥18，安装时会自动换官方 LTS）%s\n' "$Y" "$nmaj" "$O"
  else
    printf '  Node 判定：%s未安装（装 Bot 时自动装）%s\n' "$Y" "$O"
  fi
  case "$OS" in
    termux)
      # Termux / ZeroTermux 专项：手机上真正会卡住的点都在这里一次看全
      local _wl _st _ss _and _pw
      command -v termux-wake-lock >/dev/null 2>&1 && _wl="可用" || _wl="缺（pkg install -y termux-tools）"
      [ -d "$HOME/storage" ] && _st="已授权" || _st="未授权（termux-setup-storage）"
      command -v ss >/dev/null 2>&1 && _ss="ss" || _ss="无 ss（pkg install -y iproute2；不装也能用 /proc 反查）"
      _and=""; [ -x /system/bin/getprop ] && _and=$(getprop ro.build.version.release 2>/dev/null)
      [ -w "$PREFIX" ] && _pw="可写" || _pw="不可写（异常）"
      printf '  Android  ：%s（%s）\n' "${_and:-未知版本}" "$OSNAME"
      printf '  Termux   ：PREFIX %s · 唤醒锁 %s · 存储权限 %s\n' "$_pw" "$_wl" "$_st"
      printf '  端口反查 ：%s\n' "$_ss"
      printf '  后台常驻 ：菜单 2 后台启动（自带唤醒锁提示）；开机自启：菜单 8 → Termux:Boot 脚本\n'
      printf '  保活建议 ：1) 通知栏点 Acquire wakelock  2) 系统电池优化里把 Termux 设为「不受限制」\n'
      printf '             3) 从最近任务里划掉 Termux 会杀进程，别划  4) Android 12+ 开发者选项里关掉「子进程限制」\n'
      ;;
    msys)   printf '  提示     ：请用 MINGW64 终端运行，不要用 cmd / PowerShell\n' ;;
    macos)  printf '  提示     ：没装 brew 的话先装 Homebrew，否则依赖装不上\n' ;;
    alpine) printf '  提示     ：Alpine 需先 apk add bash，本脚本依赖 bash 特性\n' ;;
    *)      [ -z "$SERVICE" ] && printf '  提示     ：没有 systemd，长期运行用 tmux\n' ;;
  esac
  printf '\n%s  按回车返回%s' "$Y" "$O"; read -r _
}

#------------------------------------------------------------
#  列表
#------------------------------------------------------------
do_list(){
  local l id nm kd dr nt mark
  banner "Bot 清单 · 共 ${#BOTS[@]} 项"
  printf '  %s%-3s %-16s %-6s %-18s%s\n' "$D" "ID" "NAME" "TYPE" "DIR" "$O" >&2
  printf '  %s──────────────────────────────────────────────%s\n' "$D" "$O" >&2
  for l in "${BOTS[@]}"; do
    id=$(f "$l" 1); nm=$(f "$l" 2); kd=$(f "$l" 3); dr=$(f "$l" 4); nt=$(f "$l" 7)
    mark=" "
    [ -d "$HOME/$dr" ] && mark="${CHIP} ● 已装 ${O}"
    printf '  %s%-3s%s %s%-16s%s %s%-6s%s %s%-18s%s %s\n' \
      "$C" "$id" "$O" "$W" "$nm" "$O" "$P" "$kd" "$O" "$D" "~$dr" "$O" "$mark" >&2
    printf '      %s%s%s\n\n' "$D" "$nt" "$O" >&2
  done
  printf '%s  ── 装好后敲 hzab 回车即可回来%s\n' "$D" "$O" >&2
}

#------------------------------------------------------------
#  检查清单里的地址是否还活着
#------------------------------------------------------------
# 探测单个地址：先 HEAD，服务器不支持 HEAD 时用 Range GET 再探一次
probe_url(){
  local u="$1" code
  code=$(curl -sIL -o /dev/null -m 12 -w '%{http_code}' "$u" 2>/dev/null)
  case "$code" in
    200|204|206|301|302|303|307|308) echo "$code"; return 0 ;;
  esac
  code=$(curl -sL -r 0-0 -o /dev/null -m 12 -w '%{http_code}' "$u" 2>/dev/null)
  echo "${code:-000}"
}

do_verify(){
  load_manifest
  printf '\n清单来源：%s\n\n' "$MANIFEST_SRC"
  local l nm b6 u code ok_u list
  for l in "${BOTS[@]}"; do
    nm=$(f "$l" 2); b6=$(f "$l" 6)
    if [ -n "$b6" ]; then
      u=$(pick_binurl "$b6" 2>/dev/null) || u=""
      list="$u"
    else
      list=$(f "$l" 5)
    fi
    ok_u=""
    local IFS=';'
    for u in $list; do
      [ -n "$u" ] || continue
      code=$(probe_url "$u")
      case "$code" in
        200|204|206|301|302|303|307|308) ok_u="$u"; break ;;
      esac
    done
    unset IFS
    if [ -n "$ok_u" ]; then
      printf '  %s✔%s %-16s %s\n' "$G" "$O" "$nm" "$ok_u"
    else
      printf '  %s✘%s %-16s %s\n' "$R" "$O" "$nm" "${list:-无可用地址}"
    fi
  done
  printf '\n'
}

#------------------------------------------------------------
#  备份 / 恢复：打包 Bot 目录（不含依赖目录），可回滚
#------------------------------------------------------------
bdir(){ printf '%s/backups' "$BASE"; }

prune_backups(){
  local dr="$1" keep="${CFG_KEEP_BACKUPS:-5}" n=0 f
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    n=$((n+1))
    [ "$n" -gt "$keep" ] && rm -f "$f" 2>/dev/null
  done < <(ls -1t "$(bdir)/$dr"-*.tar.gz 2>/dev/null)
  return 0
}

backup_bot(){
  local dir="$1" b tag f sz
  [ -d "$HOME/$dir" ] || { warn "没有安装：~/$dir"; return 1; }
  if [ "$DRYRUN" = 1 ]; then
    printf '%s   [模拟] 备份 ~/%s → %s/%s-时间.tar.gz%s\n' "$D" "$dir" "$(bdir)" "$dir" "$O" >&2
    return 0
  fi
  b=$(bdir)
  mkdir -p "$b" || { warn "建不了备份目录：$b"; return 1; }
  tag=$(date +%Y%m%d-%H%M%S 2>/dev/null || date +%s)
  f="$b/$dir-$tag.tar.gz"
  say "备份 ~/$dir（自动跳过 node_modules / .venv 等依赖目录）"
  if ! tar -czf "$f" -C "$HOME" \
        --exclude="$dir/node_modules" --exclude="$dir/.venv" --exclude="$dir/venv" \
        --exclude="$dir/__pycache__" --exclude="$dir/.run.pid" --exclude="$dir/.stop" \
        --exclude="$dir/*.log" "$dir" 2>>"$LOG" || ! tar -tzf "$f" >/dev/null 2>&1; then
    rm -f "$f" 2>/dev/null
    warn "备份失败（详情见 $(disp "$LOG")）"
    return 1
  fi
  sz=$(du -h "$f" 2>/dev/null | awk '{print $1}')
  ok "已备份：$(disp "$f")（${sz:-?}）"
  prune_backups "$dir"
  return 0
}

restore_backup(){
  local name="$1" b f top bad tmp old dr ran=0
  b=$(bdir)
  f="$name"
  [ -f "$f" ] || f="$b/$(basename "$name")"
  [ -f "$f" ] || { warn "找不到备份：$name（用 $CMDNAME backups 查看）"; return 1; }
  tar -tzf "$f" >/dev/null 2>&1 || { warn "备份损坏或不是 tar.gz：$(basename "$f")"; return 1; }
  bad=$(tar -tzf "$f" 2>/dev/null | grep -E '(^/|(^|/)\.\.(/|$))' | head -n1)
  [ -n "$bad" ] && { warn "备份里含不安全路径（$bad），拒绝恢复"; return 1; }
  top=$(tar -tzf "$f" 2>/dev/null | head -n1 | cut -d/ -f1)
  [ -n "$top" ] || { warn "备份是空的，拒绝恢复"; return 1; }
  if tar -tzf "$f" 2>/dev/null | cut -d/ -f1 | sort -u | grep -qvx "$top"; then
    warn "备份包含多个顶层目录，拒绝恢复"
    return 1
  fi
  safe_dir "$top" || { warn "顶层目录名不安全：$top，拒绝恢复"; return 1; }
  dr="$top"
  if [ "$DRYRUN" = 1 ]; then
    printf '%s   [模拟] 停止并还原 ~/%s ← %s%s\n' "$D" "$dr" "$f" "$O" >&2
    return 0
  fi
  if [ -n "$(bot_pid "$dr")" ]; then
    ran=1
    svc_stop "$dr" >/dev/null 2>&1 || true
  fi
  tmp="$BASE/.restore.$$"
  old="$HOME/$dr.restore-old.$$"
  rm -rf "$tmp" "$old"
  mkdir -p "$tmp" || { warn "建不了临时目录：$tmp"; return 1; }
  if ! tar -xzf "$f" -C "$tmp" 2>>"$LOG"; then
    rm -rf "$tmp"
    warn "解压失败（详情见 $(disp "$LOG")）"
    return 1
  fi
  if [ -d "$HOME/$dr" ]; then
    if ! mv "$HOME/$dr" "$old"; then
      rm -rf "$tmp"
      warn "挪开旧目录失败，未做任何改动"
      return 1
    fi
  fi
  if mv "$tmp/$dr" "$HOME/$dr"; then
    rm -rf "$tmp" "$old"
    ok "已恢复 ~/$dr（来自 $(basename "$f")）"
    if [ "$ran" = 1 ]; then
      if svc_start "$dr" >/dev/null 2>&1; then ok "原来在运行，已重新启动 $dr"
      else warn "恢复成功但自动启动失败，手动 $CMDNAME start $dr"; fi
    fi
    return 0
  fi
  [ -d "$old" ] && mv "$old" "$HOME/$dr" 2>/dev/null
  rm -rf "$tmp"
  warn "恢复失败，已回滚到原目录"
  return 1
}

# 备份列表 / 选择恢复（供菜单和命令行共用）
backups_say(){
  local b f n=0 d sz
  b=$(bdir)
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    n=$((n+1))
    d=$(date -r "$f" '+%Y-%m-%d %H:%M' 2>/dev/null || echo '时间未知')
    sz=$(du -h "$f" 2>/dev/null | awk '{print $1}')
    printf '%s%2d%s  %s  %s  %s\n' "$C" "$n" "$O" "$d" "${sz:-?}" "$(basename "$f")"
  done < <(ls -1t "$b"/*.tar.gz 2>/dev/null)
  [ "$n" -gt 0 ] || printf '%s  还没有备份。用 %s --backup <编号|名称> 创建。%s\n' "$D" "$CMDNAME" "$O"
  return 0
}

settings_menu(){
  local act v l dr f n=0 list=()
  while true; do
    act=$(menu "设置与备份" "配置文件：$(disp "$SETTINGS")" \
      1 "GitHub 镜像源（当前：$(mirror_label "$CFG_GH_MIRROR")）" \
      2 "崩溃自动重启守护（当前：$([ "$CFG_AUTO_RESTART" = 1 ] && echo 开 || echo 关)）" \
      3 "npm 源（当前：${CFG_NPM_REGISTRY:-自动 / 国内 npmmirror}）" \
      4 "PyPI 源（当前：${CFG_PIP_INDEX:-自动 / 国内清华}）" \
      5 "备份保留数量（当前：$CFG_KEEP_BACKUPS 份）" \
      6 "立即备份某个 Bot" \
      7 "备份列表 / 恢复" \
      0 "返回上级") || return
    case "$act" in
      0|"") return ;;
      1) cls
         printf '%s可选镜像：%s\n' "$W" "$O"
         printf '  auto      自动回退（默认）\n  direct    直连 raw\n  ghproxy   gh-proxy.com\n  mihomo    ghproxy.mihomo.me\n  jsdelivr  cdn.jsdelivr.net\n  gcore     gcore.jsdelivr.net\n  fastly    fastly.jsdelivr.net\n'
         printf '  自定义    任意模板，用 __P__ 代表文件路径，如 https://xxx/gh/huazhao698/bot-installer@main/__P__\n\n'
         v=$(ask "镜像" "填镜像名或模板（当前：$CFG_GH_MIRROR；直接回车不修改）")
         case "$v" in
           '') ;;
           auto|direct|ghproxy|mihomo|jsdelivr|gcore|fastly|http://*|https://*)
             CFG_GH_MIRROR="$v"; settings_save && ok "已保存：gh_mirror=$v（下次下载立即生效）" ;;
           *) warn "无效值，未修改" ;;
         esac ;;
      2)
         if [ "$CFG_AUTO_RESTART" = 1 ]; then CFG_AUTO_RESTART=0; else CFG_AUTO_RESTART=1; fi
         settings_save && ok "崩溃自动重启：$([ "$CFG_AUTO_RESTART" = 1 ] && echo 已开启 || echo 已关闭)" ;;
      3)
         v=$(ask "npm" "填 npm registry 地址（当前：${CFG_NPM_REGISTRY:-空，自动}；留空=恢复自动）")
         case "$v" in
           ''|http://*|https://*) CFG_NPM_REGISTRY="$v"; settings_save && ok "已保存：npm_registry=${v:-自动}" ;;
           *) warn "需以 http:// 或 https:// 开头，未修改" ;;
         esac ;;
      4)
         v=$(ask "pip" "填 PyPI simple 地址（当前：${CFG_PIP_INDEX:-空，自动}；留空=恢复自动）")
         case "$v" in
           ''|http://*|https://*) CFG_PIP_INDEX="$v"; settings_save && ok "已保存：pip_index=${v:-自动}" ;;
           *) warn "需以 http:// 或 https:// 开头，未修改" ;;
         esac ;;
      5)
         v=$(ask "备份" "每个 Bot 保留几份备份（1-99，当前 $CFG_KEEP_BACKUPS）")
         case "$v" in
           [1-9]|[1-9][0-9]) CFG_KEEP_BACKUPS="$v"; settings_save && ok "已保存：keep_backups=$v" ;;
           '') ;;
           *) warn "请输入 1-99，未修改" ;;
         esac ;;
      6) cls; do_list
         v=$(ask "备份" "要备份的 Bot 编号或名称（填 all = 全部已安装）")
         [ -n "$v" ] || continue
         if [ "$v" = all ]; then
           for l in "${BOTS[@]}"; do dr=$(f "$l" 4); [ -d "$HOME/$dr" ] && backup_bot "$dr"; done
         elif l=$(resolve_bot "$v"); then
           backup_bot "$(f "$l" 4)" || true
         else
           warn "清单里没有 $v"
         fi ;;
      7) cls
         printf '%s备份列表（新的在前）：%s\n\n' "$W" "$O"
         n=0; list=()
         while IFS= read -r f; do
           [ -n "$f" ] || continue
           n=$((n+1)); list+=("$f")
           printf '%s%2d%s  %s  %s  %s\n' "$C" "$n" "$O" "$(date -r "$f" '+%m-%d %H:%M' 2>/dev/null || echo '时间未知')" "$(du -h "$f" 2>/dev/null | awk '{print $1}')" "$(basename "$f")"
         done < <(ls -1t "$(bdir)"/*.tar.gz 2>/dev/null)
         [ "$n" -gt 0 ] || { warn "还没有备份"; continue; }
         printf '\n'
         v=$(ask "恢复" "要恢复第几份（直接回车返回，不改动当前数据）")
         [ -n "$v" ] || continue
         case "$v" in *[!0-9]*) warn "请输入编号"; continue ;; esac
         if [ "$v" -lt 1 ] || [ "$v" -gt "$n" ]; then warn "编号超出范围"; continue; fi
         local _auto="$AUTO"
         AUTO=0
         if confirm "恢复备份" "将用 $(basename "${list[$((v-1))]}") 覆盖当前 Bot 目录\n在跑的会先停止，失败自动回滚，确定？"; then
           AUTO="$_auto"
           restore_backup "${list[$((v-1))]}" || true
         fi
         AUTO="$_auto" ;;
    esac
  done
}

#------------------------------------------------------------
#  主程序
#------------------------------------------------------------
# 被 source 时只载入函数，供自动化测试调用（正常执行不受影响）
# shellcheck disable=SC2317  # 供测试时 source 载入函数用
if [ "${BOTM_LIB:-0}" = 1 ]; then return 0 2>/dev/null || exit 0; fi

case "${1:-}" in
  --list|-l) load_manifest; do_list; exit 0 ;;
  --verify|--checkurl) do_verify; exit 0 ;;
  --self-update)
    persist_self
    TS=$(date +%s)
    SELF_URLS=(); VER_URLS=()
    while IFS= read -r u; do SELF_URLS+=("$u"); done < <(repo_urls bot-install.sh)
    while IFS= read -r u; do VER_URLS+=("$u"); done < <(repo_urls version)
    # 直连 raw 首条加时间戳，防 CDN/本地缓存拿到旧文件
    SELF_URLS[0]="${SELF_URLS[0]}?t=$TS"; VER_URLS[0]="${VER_URLS[0]}?t=$TS"
    # 版本文件是唯一真源：name / version / md5。拿不到就退回"语法能过就装"
    WANT_MD5=""; WANT_VER=""
    for url in "${VER_URLS[@]}"; do
      if curl -fsSL --connect-timeout 6 --max-time 20 -o "$BASE/ver.new" "$url" 2>/dev/null; then
        WANT_MD5=$(sed -n 's/^md5=//p' "$BASE/ver.new" 2>/dev/null | head -n1 | tr -d ' \r')
        WANT_VER=$(sed -n 's/^version=//p' "$BASE/ver.new" 2>/dev/null | head -n1 | tr -d ' \r')
        [ -n "$WANT_MD5" ] && break
      fi
    done
    rm -f "$BASE/ver.new"
    if [ -n "$WANT_VER" ]; then
      printf '远端版本：%s（本地 %s）\n' "$WANT_VER" "$VERSION"
      if [ "$WANT_VER" = "$VERSION" ] && [ "$WANT_MD5" = "$(md5of "$SELFCOPY" 2>/dev/null)" ]; then
        printf '已经是最新，无需更新。\n'; exit 0
      fi
    fi
    okflag=0; tried=0
    for url in "${SELF_URLS[@]}"; do
      tried=$((tried+1))
      printf '尝试：%s\n' "${url%%\?*}"
      rm -f "$BASE/installer.new"
      if ! curl -fsSL --connect-timeout 8 --max-time 60 --retry 1 -o "$BASE/installer.new" "$url" 2>/dev/null; then
        printf '下载失败，换下一个\n'; continue
      fi
      if [ ! -s "$BASE/installer.new" ] || ! bash -n "$BASE/installer.new" 2>/dev/null; then
        printf '文件不完整或语法不通过（%s 字节），换下一个\n' "$(wc -c <"$BASE/installer.new" 2>/dev/null | tr -d ' ')"; continue
      fi
      GOT_MD5=$(md5of "$BASE/installer.new")
      if [ -n "$WANT_MD5" ] && [ "$GOT_MD5" != "$WANT_MD5" ]; then
        printf 'md5 校验不符（拿到 %s，应为 %s），换下一个\n' "${GOT_MD5:-空}" "$WANT_MD5"; continue
      fi
      NEWV=$(grep -m1 '^VERSION=' "$BASE/installer.new" | cut -d'"' -f2)
      mkdir -p "$(dirname "$SELFCOPY")"
      # 先写同目录临时文件再 mv：直接 cp 覆盖正在执行的本脚本，bash 可能读到半截
      cp -f "$BASE/installer.new" "$SELFCOPY.new.$$" && chmod +x "$SELFCOPY.new.$$" \
        && mv -f "$SELFCOPY.new.$$" "$SELFCOPY"
      # 脚本本体也一起更新（用文件方式运行时才有意义）
      if [ -f "$SELF" ] && [ "$SELF" != "$SELFCOPY" ] && [ "$PERSIST_SKIP" = 0 ]; then
        cp -f "$BASE/installer.new" "$SELF.new.$$" 2>/dev/null && chmod +x "$SELF.new.$$" 2>/dev/null \
          && mv -f "$SELF.new.$$" "$SELF" 2>/dev/null
      fi
      rm -f "$BASE/installer.new"
      if [ "${NEWV:-}" = "$VERSION" ]; then
        printf '%s已更新：版本号没变（%s），但本地文件和远端不一致（改过或上次没下全），已按远端重写（%s）%s\n' \
          "$G" "$VERSION" "$SELFCOPY" "$O"
      else
        printf '%s已更新：%s → %s（%s）%s\n' "$G" "$VERSION" "${NEWV:-未知版本}" "$SELFCOPY" "$O"
      fi
      [ -n "$WANT_MD5" ] && printf '%s  md5 已校验：%s%s\n' "$D" "$GOT_MD5" "$O"
      okflag=1
      break
    done
    if [ "$okflag" != 1 ]; then
      printf '%s拉取失败或校验不通过（试了 %s 个源），保持当前版本 %s%s\n' "$Y" "$tried" "$VERSION" "$O"
      printf '多半是网络问题，稍后重试，或换一条入口命令再跑 --self-update\n'
    fi
    exit 0 ;;
  --update|-u) load_manifest; printf '清单已更新：%s（%s 项）\n' "$MANIFEST_SRC" "${#BOTS[@]}"; exit 0 ;;
  --install|-i)
    # 一条命令直接装：--install <编号|名称> [--qq 机器人QQ] [--password 密码]
    shift
    sel=""; qqarg=""; passarg=""; startafter=0
    while [ $# -gt 0 ]; do
      case "$1" in
        --qq)       qqarg="${2:-}";   shift 2 2>/dev/null || shift ;;
        --password) passarg="${2:-}"; shift 2 2>/dev/null || shift ;;
        --fresh)    export BOTM_FRESH=1; shift ;;
        --start)    startafter=1; shift ;;
        -*)         shift ;;
        *)          sel="$1"; shift ;;
      esac
    done
    if [ -z "$sel" ]; then
      printf '用法：bash %s --install <编号|名称> [--qq 机器人QQ] [--password 密码]\n' "$(basename "$0")"
      printf '例：  bash %s --install 8 --qq 123456789\n' "$(basename "$0")"
      exit 2
    fi
    AUTO=1; export BOTM_AUTO=1
    [ -n "$qqarg" ]   && export BOTM_QQ="$qqarg"
    [ -n "$passarg" ] && export BOTM_PROTOPASS="$passarg"
    load_manifest
    hit=""
    for l in "${BOTS[@]}"; do
      if [ "$(f "$l" 1)" = "$sel" ] || [ "$(f "$l" 2)" = "$sel" ]; then hit="$l"; break; fi
    done
    if [ -z "$hit" ]; then
      printf '清单里没有 "%s"，用 --list 看编号\n' "$sel"; exit 2
    fi
    do_install "$hit" || { printf '\n%s  这次没装成，原因看上面的提示（日志：%s）%s\n' "$R" "$LOG" "$O"; exit 1; }
    if [ "$startafter" = 1 ]; then
      printf '\n%s  --start：装完直接后台起%s\n' "$D" "$O"
      if ! svc_start "$(f "$hit" 4)"; then
        printf '%s  装好了但启动没成功，用 %s log %s 看输出%s\n' "$Y" "$CMDNAME" "$(f "$hit" 4)" "$O"
        exit 1
      fi
    fi
    printf '\n完成。之后：%s start %s 启动 / %s status 看状态 / %s 进菜单\n' \
      "$CMDNAME" "$(f "$hit" 1)" "$CMDNAME" "$CMDNAME"
    exit 0 ;;
  --uninstall|--remove)
    shift
    sel="${1:-}"
    lock_acquire || exit 1
    [ -n "$sel" ] || { printf '用法：bash %s --uninstall <编号|名称>\n' "$(basename "$0")"; exit 2; }
    load_manifest
    hit=""
    for l in "${BOTS[@]}"; do
      if [ "$(f "$l" 1)" = "$sel" ] || [ "$(f "$l" 2)" = "$sel" ]; then hit="$l"; break; fi
    done
    [ -n "$hit" ] || { printf '清单里没有 "%s"，用 --list 看编号\n' "$sel"; exit 2; }
    nm=$(f "$hit" 2); dr=$(f "$hit" 4)
    safe_dir "$dr" || { printf '目录名不安全，拒绝删除：[%s]\n' "$dr"; exit 2; }
    if [ -d "$HOME/$dr" ]; then
      rm -rf "${HOME:?}/$dr" && printf '已删除：%s（~/%s）\n' "$nm" "$dr"
    else
      printf '没有安装：%s（~/%s 不存在）\n' "$nm" "$dr"
    fi
    exit 0 ;;
  --config|--cfg|config)
    shift || true
    if [ $# -eq 0 ]; then
      printf '当前设置（%s）：\n' "$(disp "$SETTINGS")"
      printf '  gh_mirror=%s  （%s）\n' "$CFG_GH_MIRROR" "$(mirror_label "$CFG_GH_MIRROR")"
      printf '  npm_registry=%s\n' "${CFG_NPM_REGISTRY:-（自动）}"
      printf '  pip_index=%s\n' "${CFG_PIP_INDEX:-（自动）}"
      printf '  auto_restart=%s  （0 关 / 1 开）\n' "$CFG_AUTO_RESTART"
      printf '  keep_backups=%s\n' "$CFG_KEEP_BACKUPS"
      printf '\n改法：%s config <键> <值>\n' "$CMDNAME"
      printf '  gh_mirror   auto|direct|ghproxy|mihomo|jsdelivr|gcore|fastly 或自定义模板（__P__ 代表文件路径）\n'
      printf '  npm_registry / pip_index   填地址，留空字符串恢复自动\n'
      printf '  auto_restart  0|1      keep_backups  1-99\n'
      exit 0
    fi
    _k="$1"; _v="${2:-}"
    case "$_k" in
      gh_mirror)
        case "$_v" in
          auto|direct|ghproxy|mihomo|jsdelivr|gcore|fastly|http://*|https://*) CFG_GH_MIRROR="$_v" ;;
          *) printf '无效的 gh_mirror：%s\n' "$_v" >&2; exit 2 ;;
        esac ;;
      npm_registry)
        case "$_v" in ''|http://*|https://*) CFG_NPM_REGISTRY="$_v" ;;
          *) printf 'npm_registry 需以 http:// 或 https:// 开头\n' >&2; exit 2 ;;
        esac ;;
      pip_index)
        case "$_v" in ''|http://*|https://*) CFG_PIP_INDEX="$_v" ;;
          *) printf 'pip_index 需以 http:// 或 https:// 开头\n' >&2; exit 2 ;;
        esac ;;
      auto_restart)
        case "$_v" in 0|1) CFG_AUTO_RESTART="$_v" ;;
          *) printf 'auto_restart 只能是 0 或 1\n' >&2; exit 2 ;;
        esac ;;
      keep_backups)
        case "$_v" in [1-9]|[1-9][0-9]) CFG_KEEP_BACKUPS="$_v" ;;
          *) printf 'keep_backups 只能是 1-99\n' >&2; exit 2 ;;
        esac ;;
      *) printf '未知设置项：%s（支持 gh_mirror / npm_registry / pip_index / auto_restart / keep_backups）\n' "$_k" >&2; exit 2 ;;
    esac
    settings_save && printf '已保存：%s=%s（%s）\n' "$_k" "${_v:-空}" "$(disp "$SETTINGS")"
    exit 0 ;;
  --backup|backup)
    shift || true
    load_manifest
    if [ "${1:-}" = all ] || [ "${1:-}" = --all ]; then
      _any=0
      for _l in "${BOTS[@]}"; do
        _dr=$(f "$_l" 4)
        if [ -d "$HOME/$_dr" ]; then _any=1; backup_bot "$_dr" || true; fi
      done
      [ "$_any" = 1 ] || printf '还没有安装任何 Bot。\n'
      exit 0
    fi
    [ -n "${1:-}" ] || { printf '用法：%s --backup <all|编号|名称>\n' "$CMDNAME"; exit 2; }
    _line=$(resolve_bot "$1") || { printf '清单里没有 "%s"，用 --list 看编号\n' "$1"; exit 2; }
    backup_bot "$(f "$_line" 4)" || exit 1
    exit 0 ;;
  --backups|backups)
    backups_say
    exit 0 ;;
  --restore|restore)
    shift || true
    load_manifest
    [ -n "${1:-}" ] || { printf '用法：%s --restore <备份文件名|编号|名称>\n' "$CMDNAME"; exit 2; }
    if [ -f "$1" ] || [ -f "$(bdir)/$(basename "$1")" ]; then
      restore_backup "$1" || exit 1
    else
      _line=$(resolve_bot "$1") || { printf '既不是备份文件，也不是清单里的 Bot：%s（用 %s backups 查看备份）\n' "$1" "$CMDNAME"; exit 2; }
      _dr=$(f "$_line" 4)
      _latest=$(ls -1t "$(bdir)/$_dr"-*.tar.gz 2>/dev/null | head -n1)
      [ -n "$_latest" ] || { printf '%s 还没有备份，先运行：%s --backup %s\n' "$_dr" "$CMDNAME" "$1"; exit 1; }
      printf '用最近一份备份：%s\n' "$(basename "$_latest")"
      restore_backup "$_latest" || exit 1
    fi
    exit 0 ;;
  --check|-c) do_check; exit 0 ;;
  --status|-s|--ps) load_manifest; do_status "${2:-}"; exit 0 ;;
  --logs|-g)
    load_manifest; shift
    do_logs "${1:-}"; exit 0 ;;
  --version|-v) echo "$NAME v$VERSION ($BUILD)"; exit 0 ;;
  --help|-h)
    do_list
    printf '用法：\n  bash %s                         进入菜单\n' "$(basename "$0")"
    printf '  bash %s --install 8 --qq 123456  一条命令直接装（自动确认）\n' "$(basename "$0")"
    printf '  bash %s --list                  查看支持列表\n' "$(basename "$0")"
    printf '  bash %s --check                 环境自检\n' "$(basename "$0")"
    printf '  bash %s --status [watch]        实时状态：进程/端口/内存/最后输出\n' "$(basename "$0")"
    printf '  bash %s --logs [8|go-cqhttp]    跟看日志（不带参数看安装日志）\n' "$(basename "$0")"
    printf '  bash %s --install 1 --fresh     忽略续装状态，从头重装\n' "$(basename "$0")"
    printf '  bash %s --verify                检查清单地址是否可用\n' "$(basename "$0")"
    printf '  bash %s --update                刷新清单\n' "$(basename "$0")"
    printf '  bash %s --self-update           更新脚本自身（比对 version 的 md5）\n' "$(basename "$0")"
    printf '  bash %s start 1                 直接后台启动某个 Bot\n' "$(basename "$0")"
    printf '  bash %s stop|restart|log|health <编号|名称>\n' "$(basename "$0")"
    printf '  bash %s health 1                健康检查：端口 + /status 接口\n' "$(basename "$0")"
    printf '  bash %s --install 1 --start     装完直接起（全自动一步到位）\n' "$(basename "$0")"
    printf '  bash %s doctor                  环境自检：网络/端口/空间/依赖一次看全\n' "$(basename "$0")"
    printf '  bash %s update 1                增量更新（拉代码+装依赖，失败自动回滚）\n' "$(basename "$0")"
    printf '  bash %s --backup 1              备份某个 Bot（或 --backup all 全部备份）\n' "$(basename "$0")"
    printf '  bash %s --backups               查看备份列表\n' "$(basename "$0")"
    printf '  bash %s --restore <文件|编号>   从备份恢复（在跑的会先停，失败自动回滚）\n' "$(basename "$0")"
    printf '  bash %s --config [键 值]        查看/修改持久化设置（镜像源、npm/pip 源、自动重启、备份份数）\n' "$(basename "$0")"
    printf '  bash %s --uninstall 8           删除指定 Bot（含目录）\n' "$(basename "$0")"
    printf '  DRYRUN=1 bash %s                只打印命令，不真的执行\n\n' "$(basename "$0")"
    exit 0 ;;
  # 子命令直通（和 TRSS 的 tsab/tsyz 一样：无参进界面，带参直接干这件事）
  doctor|check|diag)
    load_manifest
    do_doctor
    exit 0 ;;
  update|up)
    load_manifest
    _sel="${2:-}"
    if [ -z "$_sel" ]; then
      printf '用法：%s update <编号|名称>\n' "$CMDNAME"
      printf '  会拉最新代码、重装依赖，失败自动回滚；原来在跑的会自动重启\n'
      exit 2
    fi
    _line=$(resolve_bot "$_sel") || { printf '清单里没有 "%s"，用 --list 看编号\n' "$_sel"; exit 2; }
    do_update "$(f "$_line" 4)"
    exit $? ;;
  start|stop|restart|log|health|status|ps)
    _cmd="$1"; shift 2>/dev/null || true
    load_manifest
    _sel="${1:-}"
    if [ -z "$_sel" ]; then
      case "$_cmd" in
        status|ps) do_status ;;                 # 不带名字就看全部
        *) printf '用法：%s %s <编号|名称>\n' "$CMDNAME" "$_cmd"
           printf '  例：%s start 1 / %s log 8 / %s health 1\n' "$CMDNAME" "$CMDNAME" "$CMDNAME"
           printf '  不带参数直接敲 %s 是进菜单\n' "$CMDNAME"
           exit 2 ;;
      esac
      exit 0
    fi
    _line=$(resolve_bot "$_sel") || { printf '清单里没有 "%s"，用 --list 看编号\n' "$_sel"; exit 2; }
    _dr=$(f "$_line" 4); _nm=$(f "$_line" 2)
    case "$_cmd" in
      start)   if svc_start "$_dr"; then
                 [ "$SVC_NEW" = 1 ] && printf '%s  ✔ %s 已启动%s\n' "$G" "$_nm" "$O"
                 exit 0
               fi
               printf '%s  ✘ %s 没起来（看上面的原因；详细输出：%s log %s）%s\n' \
                 "$R" "$_nm" "$CMDNAME" "$_dr" "$O"
               exit 1 ;;
      stop)    if svc_stop "$_dr"; then exit 0; fi; exit 1 ;;
      restart) svc_stop "$_dr" >/dev/null 2>&1 || true
               if svc_start "$_dr"; then
                 [ "$SVC_NEW" = 1 ] && printf '%s  ✔ %s 已重启%s\n' "$G" "$_nm" "$O"
                 exit 0
               fi
               printf '%s  ✘ %s 没起来（看上面的原因；详细输出：%s log %s）%s\n' \
                 "$R" "$_nm" "$CMDNAME" "$_dr" "$O"
               exit 1 ;;
      log)     do_logs "$_dr" ;;
      health)  _h=$(bot_health "$_dr"); _rc=$?
               printf '%s：%s\n' "$_nm" "$_h"
               exit "$_rc" ;;
      status|ps) do_status "" "$_dr" ;;
    esac
    exit 0 ;;
  -*)
    printf '%s  未知参数：%s%s\n' "$R" "$1" "$O" >&2
    printf '%s  用 --help 看用法%s\n' "$D" "$O" >&2
    exit 2 ;;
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
    for _n in $CMDALIASES; do
      printf '%s\nexec bash "%s" "$@"\n' "$(bash_shebang)" "$SELFCOPY" > "$CMDPATH/$_n" 2>/dev/null
      chmod +x "$CMDPATH/$_n" 2>/dev/null
    done
    ensure_path_env
    if ! command -v "$CMDNAME" >/dev/null 2>&1; then
      warn "$CMDPATH 不在 PATH 里，$CMDNAME 暂时敲不出来"
      warn "临时可用：export PATH=\"$CMDPATH:\$PATH\""
      warn "或者直接：bash $SELFCOPY"
    else
      printf '%s  下次直接输 %s 进菜单（botm 等价）%s\n' "$D" "$CMDNAME" "$O"
    fi
  fi
fi
trim_log
resume_hint
load_manifest
[ "$DRYRUN" = 1 ] || preflight
printf '%s  Bot 安装管理器 v%s%s %s·%s %s%s%s\n' "$D" "$VERSION" "$O" "$D" "$O" "$D" "$OSNAME" "$O"
printf '%s  清单 %s（%s 项）%s\n' "$D" "$MANIFEST_SRC" "${#BOTS[@]}" "$O"
ver_hint
[ "$DRYRUN" = 1 ] && warn "模拟模式：只打印命令，不会真的安装"

while true; do
  items=(); ninst=0
  for l in "${BOTS[@]}"; do
    id=$(f "$l" 1); nm=$(f "$l" 2); dr=$(f "$l" 4); kd=$(f "$l" 3)
    inst=0; [ -d "$HOME/$dr" ] && { inst=1; ninst=$((ninst+1)); }
    items+=("$id" "$nm|$kd|$dr|$inst")
  done
  items+=("s" "运行状态（进程 / 端口 / 日志，实时刷新）")
  items+=("p" "协议端管理（接 QQ / 多平台）")
  items+=("m" "设置与备份（镜像源 / 自动重启 / 备份恢复）")
  items+=("l" "查看 Bot 清单（含地址与类型）")
  items+=("u" "刷新 Bot 清单")
  items+=("c" "环境自检")
  items+=("0" "退出")

  CHOOSE=$(pick_bots "选择 Bot" "$ninst" "${#BOTS[@]}" "${items[@]}") || exit 0
  [ -z "$CHOOSE" ] && continue

  case "$CHOOSE" in
    0) exit 0 ;;
    u|U) load_manifest; msg "清单" "来源：$MANIFEST_SRC\n条目：${#BOTS[@]} 个"; continue ;;
    s|S) do_status watch; continue ;;
    p|P) proto_menu; continue ;;
    m|M) settings_menu; continue ;;
    c|C) do_check; continue ;;
    l|L) cls; do_list; msg "清单" "来源：$MANIFEST_SRC\n\n远端清单改了不用更新脚本，重启脚本就会拉到新地址"; continue ;;
  esac

  hit=""
  for l in "${BOTS[@]}"; do
    [ "$(f "$l" 1)" = "$CHOOSE" ] && { hit="$l"; break; }
  done
  [ -z "$hit" ] && { warn "没有这个编号"; sleep 1; continue; }

  nm=$(f "$hit" 2); dr=$(f "$hit" 4); kd=$(f "$hit" 3)
  if [ -d "$HOME/$dr" ]; then
    # 已装：直接进启停菜单（和 TRSS 的 tsab 一样，敲命令→选号→就能启动）
    bot_menu "$nm" "$dr" "$kd"
  else
    do_install "$hit"
  fi
done