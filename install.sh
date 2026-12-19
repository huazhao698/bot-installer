#!/usr/bin/env bash
#============================================
# Bot 安装管理器 · 引导脚本（全平台）
# Android(Termux/ZeroTermux) / Linux / macOS / Windows(MSYS2) / WSL
# 作用：把主脚本 bot-install.sh 取到本地再执行（不 curl|bash，避免吃 stdin）
# 用法：
#   bash <(curl -fsSL https://cdn.jsdelivr.net/gh/huazhao698/bot-installer@main/install.sh)
#   curl -fsSLO .../install.sh && bash install.sh
#============================================
BASE_URL="https://raw.githubusercontent.com/huazhao698/bot-installer/main"
TS=$(date +%s)
# raw.githubusercontent 在部分国内线路会被 RST（curl: (35) Connection reset），
# 所以入口一律多源轮询：raw → gh-proxy → jsDelivr(cdn/gcore)。顺序按实测可用性排。
URLS=(
  "$BASE_URL/bot-install.sh?t=$TS"
  "https://gh-proxy.com/https://raw.githubusercontent.com/huazhao698/bot-installer/main/bot-install.sh"
  "https://cdn.jsdelivr.net/gh/huazhao698/bot-installer@main/bot-install.sh"
  "https://gcore.jsdelivr.net/gh/huazhao698/bot-installer@main/bot-install.sh"
)
DEST_DIR="$HOME/.bots"
TMP="$DEST_DIR/installer.sh"
mkdir -p "$DEST_DIR" 2>/dev/null || { echo "无法创建 $DEST_DIR"; exit 1; }

fetch(){   # fetch <url> <out>
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL --connect-timeout 6 --max-time 90 --retry 1 \
         --speed-limit 2048 --speed-time 10 -o "$2" "$1" 2>/dev/null
  elif command -v wget >/dev/null 2>&1; then
    wget -q -T 60 -O "$2" "$1" 2>/dev/null
  else
    return 127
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

for u in "${URLS[@]}"; do
  echo "尝试：${u%%\?*}"
  if fetch "$u" "$TMP"; then
    SIZE=$(wc -c < "$TMP" 2>/dev/null | tr -d ' ')
    if [ "${SIZE:-0}" -gt 10000 ] \
       && grep -q '^VERSION=' "$TMP" 2>/dev/null \
       && bash -n "$TMP" 2>/dev/null; then
      chmod +x "$TMP" 2>/dev/null
      echo "已获取主脚本（$SIZE 字节），启动…"
      echo
      exec bash "$TMP" "$@"
    fi
    echo "文件校验不通过（$SIZE 字节），换下一个"
  else
    echo "下载失败，换下一个"
  fi
done

echo
echo "全部地址均不可用：检查网络 / 代理后重试。"
echo "也可手动下载：$BASE_URL/bot-install.sh 然后 bash bot-install.sh"
exit 1