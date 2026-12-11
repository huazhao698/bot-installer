#!/data/data/com.termux/files/usr/bin/bash
#============================================
# Bot 安装管理器 · 引导脚本（全平台）
# Android(Termux/ZeroTermux) / Linux / macOS / Windows(MSYS2) / WSL
# 优先从本仓库取主脚本，取不到回退备用地址
# 用法：bash <(curl -fsSL https://raw.githubusercontent.com/huazhao698/bot-installer/main/install.sh)
#============================================
BASE_URL="https://raw.githubusercontent.com/huazhao698/bot-installer/main"
URLS=(
  "$BASE_URL/bot-install.sh"
  "https://aka.doubaocdn.com/s/3PB8LtUowf"
)
TMP="$HOME/.bots/installer.dl"
mkdir -p "$HOME/.bots" 2>/dev/null

for u in "${URLS[@]}"; do
  printf '尝试：%s\n' "$u"
  if curl -fsSL --connect-timeout 8 --max-time 60 -o "$TMP" "$u" 2>/dev/null; then
    if head -1 "$TMP" | grep -q bash \
       && [ "$(wc -c < "$TMP")" -gt 10000 ] \
       && bash -n "$TMP" 2>/dev/null; then
      chmod +x "$TMP"
      printf '已获取主脚本，启动…\n\n'
      exec bash "$TMP" "$@"
    fi
    printf '文件校验不通过，换下一个\n'
  fi
done
printf '\n全部地址均不可用，请检查网络后重试\n'
exit 1
