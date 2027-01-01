#!/bin/bash
set -euo pipefail

if [[ "${1:-}" == "--help" || "${1:-}" == "-h" || $# -lt 1 || $# -gt 2 ]]; then
  printf '用法：%s "iPhone 或 iPad 的名稱／UDID" [錄影秒數，預設 180]\n' "$0"
  printf '請先用 xcrun devicectl list devices 查詢裝置。影片存於 build/app-review/，不會上傳。\n'
  if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then exit 0; fi
  exit 64
fi
review_device="$1"
review_duration="${2:-180}"
if [[ ! "$review_duration" =~ ^[0-9]{2,3}$ ]]; then
  printf '錄影秒數請設定為 30–600。\n' >&2
  exit 64
fi
review_duration=$((10#$review_duration))
if (( review_duration < 30 || review_duration > 600 )); then
  printf '錄影秒數請設定為 30–600。\n' >&2
  exit 64
fi
if ! xcrun devicectl device capture screenrecording --help >/dev/null 2>&1; then
  printf '這個 Xcode 不提供 devicectl 螢幕錄影。請改用 iPhone／iPad 控制中心的「螢幕錄製」。\n' >&2
  exit 69
fi
review_root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
review_output_dir="$review_root/build/app-review"
mkdir -p "$review_output_dir"
review_stamp="$(TZ=Asia/Taipei date '+%Y%m%d-%H%M%S')"
review_output="$review_output_dir/physical-review-${review_stamp}-$$.mp4"
printf '%s\n' \
  '請先在實機確認：' \
  '1. 已安裝送審的 1.0.0（build 2），並已更新到可用的最新正式系統。' \
  '2. 手機已解鎖，停在乾淨主畫面；遊戲尚未開啟。' \
  '3. 錄影不會出現私人通知或其他不打算提供 Apple 的內容。' \
  '開始錄影後，請從主畫面點遊戲圖示，展示選擇、畫圈發射、完整對局及連線功能。' \
  '本指令只錄影，不會操作遊戲、上傳影片或宣稱已完成 QA。'
read -r -p '都準備好後按 Enter 開始；取消請按 Ctrl+C：' review_start
set +e
xcrun devicectl device capture screenrecording --device "$review_device" --destination "$review_output" --codec h264 --duration "$review_duration"
review_exit=$?
set -e
if [[ -s "$review_output" && ( $review_exit -eq 0 || $review_exit -eq 130 ) ]]; then
  printf '\n實機影片已保存：%s\n請回看確認內容，再附到 App Store Connect 的審查訊息。\n' "$review_output"
else
  printf '\n錄影未完成，請依 devicectl 的錯誤訊息排查；勿將不完整檔案交給 Apple。\n' >&2
  if [[ $review_exit -eq 0 ]]; then review_exit=1; fi
  exit "$review_exit"
fi
