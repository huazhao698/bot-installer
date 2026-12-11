#!/data/data/com.termux/files/usr/bin/bash
# 兼容文件：脚本已更名为 bot-install.sh（全平台），本文件只做转发
BASE_URL="https://raw.githubusercontent.com/huazhao698/bot-installer/main"
exec bash <(curl -fsSL "$BASE_URL/bot-install.sh") "$@"
