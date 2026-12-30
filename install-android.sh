#!/usr/bin/env bash
set -euo pipefail

project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
apk="$project_dir/build/android/ai-spinning.apk"
serial="${ANDROID_SERIAL:-}"
launch=1

usage() {
  cat <<'HELP'
安裝並開啟「陀螺對撞戰」Android 版。

用法：
  ./install-android.sh
  ./install-android.sh -s 手機序號
  ./install-android.sh --apk /完整路徑/其他版本.apk

選項：
  -s, --serial 序號   指定手機（連接多台時使用）
  --apk 路徑         指定 APK；預設使用 build/android/ai-spinning.apk
  --no-launch        安裝後不開啟遊戲
  -h, --help         顯示說明

手機須開啟「開發者選項 → USB 偵錯」，並允許這台電腦。
可用 USB 連接，或使用 adb 已配對並連接的無線裝置。
HELP
}

while (($#)); do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    -s|--serial|--apk)
      option="$1"
      if (($# < 2)) || [[ -z "$2" ]]; then
        echo "缺少 $option 的參數。" >&2
        exit 2
      fi
      if [[ "$option" == "--apk" ]]; then apk="$2"; else serial="$2"; fi
      shift 2
      ;;
    --no-launch) launch=0; shift ;;
    *) echo "未知參數：$1；使用 --help 查看說明。" >&2; exit 2 ;;
  esac
done

if [[ ! -f "$apk" ]]; then
  echo "找不到 APK：$apk" >&2
  echo "請放入 build/android/ai-spinning.apk，或使用 --apk 指定檔案。" >&2
  exit 1
fi

adb_bin="${ADB_BIN:-}"
if [[ -z "$adb_bin" ]]; then adb_bin="$(command -v adb || true)"; fi
if [[ -z "$adb_bin" ]]; then
  for sdk_dir in "${ANDROID_HOME:-}" "${ANDROID_SDK_ROOT:-}" "$HOME/Library/Android/sdk" "$HOME/Android/Sdk"; do
    if [[ -n "$sdk_dir" && -x "$sdk_dir/platform-tools/adb" ]]; then
      adb_bin="$sdk_dir/platform-tools/adb"
      break
    fi
  done
fi
if [[ -z "$adb_bin" || ! -x "$adb_bin" ]]; then
  echo "找不到 adb，請安裝 Android SDK Platform-Tools，或設定 ADB_BIN 為 adb 的完整路徑。" >&2
  exit 1
fi

devices="$("$adb_bin" devices)"
if [[ -n "$serial" ]]; then
  state="$(printf '%s\n' "$devices" | awk -v chosen_serial="$serial" '$1 == chosen_serial {print $2}')"
  if [[ "$state" != "device" ]]; then
    printf '指定手機尚未就緒：%s（%s）\n' "$serial" "${state:-未連線}" >&2
    echo "請解鎖手機並允許 USB 偵錯；unauthorized 表示尚未授權，offline 請重新連接。" >&2
    printf '%s\n' "$devices" >&2
    exit 1
  fi
else
  count="$(printf '%s\n' "$devices" | awk '$2 == "device" {n++} END {print n+0}')"
  if [[ "$count" != "1" ]]; then
    if [[ "$count" == "0" ]]; then
      echo "沒有可安裝的 Android 手機。請接上 USB、開啟 USB 偵錯，並在手機上允許此電腦。" >&2
    else
      echo "找到多台裝置，請使用 ./install-android.sh -s 手機序號 指定一台。" >&2
    fi
    printf '%s\n' "$devices" >&2
    exit 1
  fi
  serial="$(printf '%s\n' "$devices" | awk '$2 == "device" {print $1}')"
fi

printf '正在安裝到 %s：%s\n' "$serial" "$apk"
"$adb_bin" -s "$serial" install -r "$apk"
if [[ "$launch" == "1" ]]; then
  "$adb_bin" -s "$serial" shell am start -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p com.znikang.aispinning
fi
echo "安裝完成。"
