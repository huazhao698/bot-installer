#!/usr/bin/env bash
#============================================
# 兼容入口：脚本已更名为 bot-install.sh（全平台）
# 本文件只做转发，保证老链接 / 老习惯仍可用
# 用法：bash bot-install-termux.sh  →  等价于 bash bot-install.sh
#============================================
BASE_URL="https://raw.githubusercontent.com/huazhao698/bot-installer/main"
DEST="$HOME/.bots/installer.sh"

get(){
  if command -v curl >/dev/null 2>&1; then curl -fsSL --connect-timeout 6 --max-time 90 --speed-limit 2048 --speed-time 10 -o "$2" "$1" 2>/dev/null
  elif command -v wget >/dev/null 2>&1; then wget -q -T 60 -O "$2" "$1" 2>/dev/null
  else return 127; fi
}

# 本地已有副本就直接用，避免每次都联网
if [ -s "$DEST" ] && grep -q '^VERSION=' "$DEST" 2>/dev/null; then
  exec bash "$DEST" "$@"
fi

mkdir -p "$HOME/.bots" 2>/dev/null
for u in \
  "$BASE_URL/bot-install.sh?t=$(date +%s)" \
  "https://gh-proxy.com/https://raw.githubusercontent.com/huazhao698/bot-installer/main/bot-install.sh" \
  "https://cdn.jsdelivr.net/gh/huazhao698/bot-installer@main/bot-install.sh" \
  "https://gcore.jsdelivr.net/gh/huazhao698/bot-installer@main/bot-install.sh"
do
  if get "$u" "$DEST.tmp" && [ "$(wc -c < "$DEST.tmp" 2>/dev/null | tr -d ' ')" -gt 10000 ] \
     && bash -n "$DEST.tmp" 2>/dev/null; then
    mv -f "$DEST.tmp" "$DEST"; chmod +x "$DEST"
    exec bash "$DEST" "$@"
  fi
done
echo "获取主脚本失败，请直接运行：bash <(curl -fsSL $BASE_URL/install.sh)"
exit 1