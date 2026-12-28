#!/usr/bin/env bash
#============================================
# Bot 安装管理器 · 引导脚本（全平台）
# Android(Termux/ZeroTermux) / Linux / macOS / Windows(MSYS2) / WSL
# 作用：把主脚本 bot-install.sh 取到本地再执行（不 curl|bash，避免吃 stdin）
# 用法：
#   bash <(curl -fsSL https://cdn.jsdelivr.net/gh/huazhao698/bot-installer@main/install.sh)
#   curl -fsSLO .../install.sh && bash install.sh
#============================================
GH_REPO="huazhao698/bot-installer"
BASE_URL="https://raw.githubusercontent.com/$GH_REPO/main"
TS=$(date +%s)
DEST_DIR="${BOTM_BASE:-$HOME/.bots}"
TMP="$DEST_DIR/installer.sh"
VER="$DEST_DIR/version.remote"
mkdir -p "$DEST_DIR" 2>/dev/null || { echo "无法创建 $DEST_DIR"; exit 1; }

# raw.githubusercontent 在部分国内线路会被 RST（curl: (35) Connection reset），
# 所以入口一律多源轮询：raw → gh-proxy → jsDelivr(cdn/gcore/fastly)。顺序按实测可用性排。
# 额外自建镜像用 BOTM_EXTRA_URLS 追加（逗号分隔，__P__ 占位符替换为相对路径）。
src_urls(){   # src_urls <仓库内相对路径>
  local p="$1" x
  printf '%s\n' \
    "$BASE_URL/$p?t=$TS" \
    "https://gh-proxy.com/https://raw.githubusercontent.com/$GH_REPO/main/$p" \
    "https://cdn.jsdelivr.net/gh/$GH_REPO@main/$p" \
    "https://gcore.jsdelivr.net/gh/$GH_REPO@main/$p" \
    "https://fastly.jsdelivr.net/gh/$GH_REPO@main/$p"
  local IFS=,
  for x in ${BOTM_EXTRA_URLS:-}; do
    x="${x#"${x%%[![:space:]]*}"}"
    [ -n "$x" ] && printf '%s\n' "${x//__P__/$p}"
  done
}

fetch(){   # fetch <url> <out>
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL --connect-timeout 6 --max-time 90 --retry 2 --retry-delay 2 \
         --speed-limit 2048 --speed-time 10 -o "$2" "$1" 2>/dev/null
  elif command -v wget >/dev/null 2>&1; then
    wget -q -T 60 -O "$2" "$1" 2>/dev/null
  else
    return 127
  fi
}

md5of(){   # md5of <文件> → 32 位小写 md5
  if command -v md5sum >/dev/null 2>&1; then
    md5sum "$1" 2>/dev/null | cut -d' ' -f1
  elif command -v md5 >/dev/null 2>&1; then
    md5 -q "$1" 2>/dev/null
  else
    printf ''
  fi
}

if ! command -v curl >/dev/null 2>&1 && ! command -v wget >/dev/null 2>&1; then
  echo "这台机器没有 curl 也没有 wget，先装一个："
  echo "  Termux : pkg install -y curl"
  echo "  Debian : sudo apt install -y curl"
  echo "  CentOS : sudo dnf install -y curl"
  echo "  Arch   : sudo pacman -S --needed curl"
  echo "  macOS  : brew install curl"
  echo "  MSYS2  : pacman -S --needed curl"
  exit 1
fi

# —— 先取 version（name / version / md5），拿不到就退回"体积+语法"校验 ——
# 各镜像刷新时间不一样（jsDelivr 的 @main 缓存尤其慢），所以不能"第一个取到就算"：
# 把所有源里能拿到的 version 都看一遍，取语义版本最高的那组当目标。
WANT_VER=""; WANT_MD5=""
while IFS= read -r vu; do
  fetch "$vu" "$VER" || continue
  _v=$(sed -n 's/^version=//p' "$VER" 2>/dev/null | head -n1 | tr -d ' \r')
  _m=$(sed -n 's/^md5=//p' "$VER" 2>/dev/null | head -n1 | tr -d ' \r')
  [ -n "$_v" ] && [ -n "$_m" ] || continue
  if [ -z "$WANT_VER" ]; then
    WANT_VER="$_v"; WANT_MD5="$_m"
  elif [ "$_v" != "$WANT_VER" ]; then
    if [ "$(printf '%s\n%s\n' "$_v" "$WANT_VER" | sort -V 2>/dev/null | tail -n1)" = "$_v" ]; then
      WANT_VER="$_v"; WANT_MD5="$_m"
    fi
  fi
done <<EOF
$(src_urls version)
EOF
if [ -n "$WANT_VER" ]; then
  echo "目标版本：v$WANT_VER（md5 ${WANT_MD5:-未提供}）"
else
  echo "没取到 version 清单，退回基础校验"
fi

# 兜底：所有源都还没刷新到目标版本时，退而求其次用"最新能拿到的那个旧版"，
# 并明确告诉用户之后怎么升级——而不是直接报错不给装。
FB="$DEST_DIR/installer.fallback.sh"; FB_VER=""
while IFS= read -r u; do
  echo "尝试：${u%%\?*}"
  if fetch "$u" "$TMP"; then
    SIZE=$(wc -c < "$TMP" 2>/dev/null | tr -d ' ')
    GOT_MD5=$(md5of "$TMP")
    if [ -n "$WANT_MD5" ] && [ "$GOT_MD5" = "$WANT_MD5" ] \
       && bash -n "$TMP" 2>/dev/null; then
      chmod +x "$TMP" 2>/dev/null
      echo "已获取主脚本 v$WANT_VER（$SIZE 字节，md5 校验通过），启动…"
      echo
      exec bash "$TMP" "$@"
    fi
    if [ -z "$WANT_MD5" ] && [ "${SIZE:-0}" -gt 10000 ] \
       && grep -q '^VERSION=' "$TMP" 2>/dev/null \
       && bash -n "$TMP" 2>/dev/null; then
      chmod +x "$TMP" 2>/dev/null
      echo "已获取主脚本（$SIZE 字节），启动…"
      echo
      exec bash "$TMP" "$@"
    fi
    emb=$(sed -n 's/^VERSION="\{0,1\}\([0-9.]*\)"\{0,1\}$/\1/p' "$TMP" 2>/dev/null | head -n1)
    if [ -n "$emb" ] && [ "${SIZE:-0}" -gt 10000 ] && bash -n "$TMP" 2>/dev/null; then
      if [ -z "$FB_VER" ] || [ "$(printf '%s\n%s\n' "$emb" "$FB_VER" | sort -V 2>/dev/null | tail -n1)" = "$emb" ]; then
        cp -f "$TMP" "$FB" 2>/dev/null && FB_VER="$emb"
      fi
    fi
    if [ -n "$WANT_MD5" ] && [ "$GOT_MD5" != "$WANT_MD5" ]; then
      echo "md5 不符（拿到 ${GOT_MD5:-空}，应为 $WANT_MD5），换下一个源"
    else
      echo "文件校验不通过（$SIZE 字节），换下一个"
    fi
  else
    echo "下载失败，换下一个"
  fi
done <<EOF
$(src_urls bot-install.sh)
EOF

if [ -n "$FB_VER" ] && [ -s "$FB" ]; then
  echo
  echo "▲ 所有镜像都还没刷新到 v${WANT_VER:-最新}，先给你装能拿到的最新一版 v$FB_VER（功能可用）。"
  echo "  想升到 v${WANT_VER:-最新}：装完运行 hzab --self-update，或过几分钟重跑本命令。"
  echo
  chmod +x "$FB" 2>/dev/null
  exec bash "$FB" "$@"
fi

echo
echo "全部地址均不可用：检查网络 / 代理后重试。"
echo "也可手动下载：$BASE_URL/bot-install.sh 然后 bash bot-install.sh"
exit 1
