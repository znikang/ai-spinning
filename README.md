# AI Spinning 陀螺對撞戰

使用 Three.js 製作的觸控 3D 陀螺對戰網頁遊戲。手指畫圈蓄力，放手後與電腦陀螺對撞；擊出對手或維持旋轉到最後即可獲勝。

## 遊戲內容

- 四種陀螺：平衡型、攻擊型、防禦型、持久型。
- 三種場地：標準盤、深碗、平盤。
- 場地機關：加速、跳躍、吸收對手轉速。
- 碰撞音效、震動與對戰勝負計分。

## 啟動網頁版

網頁與 Three.js 檔案皆位於 `www/`，不需建置即可執行。在專案目錄啟動靜態伺服器：

```sh
python3 -m http.server 8080 --directory www
```

使用瀏覽器開啟 http://localhost:8080 。在戰鬥盤上快速畫圈，放手發射；可使用滑鼠或觸控操作。

## 行動 App 設定

保留舊版 Capacitor 套件與設定檔。目前行動版使用 `native/` 的 Godot 原生引擎；可直接用 Xcode 開啟 `ios/AiSpinningRelease.xcodeproj` 編譯 iPhone 版本。

## 原生 iOS／Android 版本

`native/` 為 Godot 4.6.3 原生 3D 遊戲，支援單人與雙人區網／手機熱點對戰，不使用 WebView。開啟 `native/project.godot` 執行；建置方式見 `native/README.md`，上架狀態與限制見 `native/docs/release.md`。目前優先準備 iOS／TestFlight，Android 提供測試 APK。

直接編譯 iOS：`open /Users/kk/ai-spinning/ios/AiSpinningRelease.xcodeproj`。在 Xcode 選自己的簽章 Team 與實體 iPhone，按 ⌘R。修改 Godot 遊戲後，iOS 匯出路徑已設為 `../ios/AiSpinningRelease.zip`，可更新同一份 Xcode 專案。

## 一行安裝 Android 測試版

接上手機，開啟「開發者選項 → USB 偵錯」，並允許這台電腦，接著執行：

```sh
cd /Users/kk/ai-spinning
./install-android.sh
```

腳本會自動尋找 adb、使用 `build/android/ai-spinning.apk` 安裝並開啟遊戲。連接多台裝置時使用 `./install-android.sh -s 手機序號`；其他選項見 `./install-android.sh --help`。重新建置後，將新 APK 放回上述位置，或用 `--apk` 指定新版檔案。

## QR code 連線

房主按「開房」顯示房間碼，另一台手機在遊戲內按「掃碼加入」。Android 開熱點後，先用系統相機掃「① 連上熱點」，連上後再回遊戲掃「② 加入房間」。手動輸入 IP 仍可使用；掃碼影像只在本機處理。

iOS 重新用 Xcode 按 ⌘R 安裝，Android 執行 `./install-android.sh` 安裝最新包。兩台手機都要更新。

蓄力預覽已改為雙向同步，雙方都能看見對手蓄力時旋轉與陀螺種類。請兩台都更新，再重新開房掃碼，不能沿用舊房間碼。
