#!/data/data/com.termux/files/usr/bin/bash
#============================================
# 手机 Bot 安装管理器 · 引导脚本
# 优先从本仓库取主脚本，取不到再回退到备用地址
# 用法：bash <(curl -fsSL https://raw.githubusercontent.com/huazhao698/bot-installer/main/install.sh)
#============================================
BASE_URL="https://raw.githubusercontent.com/huazhao698/bot-installer/main"
URLS=(
  "$BASE_URL/bot-install-termux.sh"
  "https://aka.doubaocdn.com/s/2bpOGne0OZ"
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
