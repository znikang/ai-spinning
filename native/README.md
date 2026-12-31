# 陀螺對撞戰：原生行動版

Godot 4.6.3 原生 3D 遊戲，使用原生渲染與 GDScript 物理模擬，沒有 WebView 或 JavaScript 執行層。原本網頁版仍保留在儲存庫的 `www/`。

## 執行

用 Godot 4.6.3 開啟此目錄的 `project.godot`，按 F6／F5 執行。滑鼠或手指在盤上快速畫圈，蓄力中的陀螺會即時跟隨手勢正反旋轉，放手發射。可切換四種陀螺、三種場地，場地有加速、跳躍及吸收轉速機關。

## 中文字型

全域介面使用隨 App 打包的 `fonts/NotoSansTC-Regular.otf`，由 `ui/theme.tres` 指定，避免 iOS／Android 缺少系統中文字型時出現方框。字型授權放在 `fonts/OFL.txt`，並顯示於 App 的隱私權與授權視窗。

## 雙人與手機熱點

兩台裝置需使用相同遊戲版本，連上同一個 Wi-Fi／手機熱點。

1. 房主按「好友對戰」→「建立房間」，顯示房間 QR code；有多個區網位址時可從上方選單切換。
2. 對手在「好友對戰」按「掃碼加入朋友的房間」，允許相機權限，掃房間碼即可加入。也可保留輸入 IP 的「使用 IP 加入」。兩人分別畫圈蓄力，放手後自動開戰。
蓄力角度與陀螺選擇會雙向同步，房主與加入方都能在發射前看到對方轉動。本機手勢仍即時顯示，不等待網路回傳。此次連線版本為 2，兩台都必須更新，並重新開房掃新碼。

3. 房主負責全部物理計算，每秒傳送 30 次戰況；對手僅傳送經範圍檢查的蓄力與陀螺選擇。
4. 房主按「重新準備」或「再挑戰一次」開始新回合。房主離線或 App 切到背景會取消對戰。

Android 的「開手機熱點」使用和 `ai-fight` 相同的 LocalOnlyHotspot 原理，改以 Kotlin Godot 外掛整合，不提供網際網路。開熱點後會自動開房並顯示兩個分頁：先用手機系統相機掃「① 連上熱點」的 Wi-Fi 碼，連上後回遊戲按「掃碼加入」，掃「② 加入房間」的房間碼。仍可手動輸入熱點名稱／密碼。Android 13 以上詢問鄰近裝置權限，舊版詢問定位權限；拒絕時仍能使用既有 Wi-Fi。iPhone 請手動開啟系統個人熱點，或加入 Android 熱點／同 Wi-Fi。兩平台以 ENet UDP 28741 通訊，不沿用 ai-fight 的瀏覽器 WebSocket 協定；網頁版不能加入原生版。

相機掃描只在按「掃碼加入」後啟用；關閉掃碼視窗即停止相機，影像不保存、不上傳。iOS 使用原生相機與 Vision QR 解碼外掛；Android 使用原生相機與離線 ZXing 解碼，無需 Google Play 服務。房間碼只接受本遊戲版本及私有區網 IPv4 位址；其他網址或 Wi-Fi 碼不會直接開啟外部網站。請在真實 iPhone、Android 測試熱點互連、權限拒絕、切換背景與不同螢幕尺寸；桌面程序測試不能替代實機測試。

## 連線畫面平滑

加入方以約 67 毫秒的快照緩衝在畫面幀之間插值位置、轉速與未折返的旋轉角度；短暫缺包最多預測 50 毫秒，之後停止預測，避免失聯時自行漂移。物理計算與勝負仍由房主決定。同步封包有序號與回合識別，重設後會忽略舊回合封包。兩台裝置都重新安裝新版才能取得完整修正。

## 建置 Android

需要 JDK 17 以上、Android SDK 36、Godot 4.6.3 和對應 export templates。先建置熱點外掛：

```sh
cd platform/android
./gradlew installPlugin
cd ../..
godot --headless --editor --import
mkdir -p build/android
godot --headless --install-android-build-template --export-debug "Android Debug" build/android/ai-spinning.apk
```

在 Godot Editor Settings 設定 JDK 與 Android SDK 路徑。正式版使用 `--export-release Android build/android/ai-spinning.aab`，需先設定自己的 release keystore；不要使用 debug 簽章上架。匯出設定為 target API 36、min API 26、arm64，遊戲版本 1.0.0／versionCode 1。每次正式上傳都需提高 versionCode。金鑰與密碼不應提交到 Git。

## 建置 iOS

安裝對應 iOS export template，在 Godot 的 iOS 匯出設定填入 Apple Team ID，執行匯出後以 Xcode 開啟產生的專案。Bundle ID 為 `com.znikang.aispinning`，最低 iOS 16。選自己的簽章 Team、實機執行，再 Archive／TestFlight。匯出設定已加入區域網路用途說明與無額外加密聲明。Godot 匯出器產生的 PrivacyInfo.xcprivacy 必須包含於最終 App 並與實際 API 使用一致。

## 驗證

```sh
godot --headless --path . --script tests/battle_test.gd
godot --headless --path . --script tests/font_test.gd
godot --headless --path . --script tests/snapshot_buffer_test.gd
godot --headless --path . --script tests/pairing_test.gd
godot --headless --path . --script tests/scanner_state_test.gd
python3 tests/run_lan.py
python3 tests/run_lan.py tests/qr_lan_test.gd
python3 tests/run_lan.py tests/network_motion_test.gd
python3 tests/run_lan.py tests/peer_charge_test.gd
```

物理測試覆蓋 96 組場地／陀螺／方向，以及同時停止、重疊與輸入上下限。雙程序連線測試檢查協定握手、拒絕非法蓄力、狀態傳輸及斷線。

上架尚待完成的項目與官方要求見 `docs/release.md`。這是可測試的原生版本，並不表示已完成實機驗證或通過商店審查。

## Web 物理與場地位置

以 Web 在 60 FPS 時的更新節奏為基準：固定 60 Hz 遊戲幀，每幀六次 360 Hz 微步；Godot 的 120 Hz 權威時鐘每兩次推進一個遊戲幀，網路戰況維持 30 Hz。對齊發射位置、機關先於碰撞的順序、碰撞亂數強度、約 70 ms 的強碰撞停頓，以及出界後的位移與翻落。加入方在停頓期間不預測位移，結果顯示後仍插值翻落動畫。

鏡頭固定三種場地的盤緣中心於畫面相同位置；改變碗深只改變實際深度。畫圈中心依目前可見的發射位置投影計算，不再寫死為螢幕高度比例。

`tests/web_physics_test.gd` 比對由原始 `www/index.html` 的移動、機關與碰撞函式生成的 24 組、192 個基準檢查點；固定碰撞亂數，排除畫面與聲音副作用。重建基準的指令在 `tests/generate_web_physics.cjs`。`tests/arena_layout_test.gd` 檢查手機、長螢幕與平板比例下切換場地的位置。這些測試不代表實機觸控手感或網路延遲完全相同。
