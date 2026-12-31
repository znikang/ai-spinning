# 原生版上架準備

目標：Apple App Store、Google Play。Bundle／package ID：`com.znikang.aispinning`。尚未上傳或送審。

目前發行順序：使用現有 Apple Developer 帳號先準備 iOS／TestFlight；Android 先提供測試 APK，Google Play 帳號與正式 upload key 尚未準備。

## 本機驗證結果

- 96 組物理回合與邊界情境通過。
- 兩個獨立 Godot 程序的 ENet 連線、非法蓄力拒絕、同步與斷線測試通過。
- 原生桌面渲染與發射場景通過，預覽圖不是手機實機截圖。
- Android Kotlin 熱點外掛建置與 lintRelease 檢查通過、target API 36 debug APK 建置通過，APK v2 簽章驗證通過。
- iOS 原生 Release 引擎以 Xcode 27.3／iphoneos SDK 編譯與 Archive 通過。現有 Apple Developer 自動簽章成功，已匯出 App Store Connect／TestFlight 用正式分發 IPA；完整簽章、正式 profile、無除錯 entitlement、Bundle ID、區網用途說明與隱私 manifest 均已核對。
- 官方 Godot 4.6.3 範本的 simulator 靜態庫實際只有 x86_64，與其宣告的 arm64 simulator 不一致；本機 arm64 模擬器連結失敗，尚未解決。實機 arm64 建置成功，兩者需分開看待。
- 沒有連線中的實體 iPhone／Android 可供安裝測試。未上傳 IPA 到 App Store Connect／TestFlight，未送審。

## 已提供

- Godot 原生遊戲、單人與雙人區網對戰。
- Android LocalOnlyHotspot Kotlin 外掛與拒絕權限說明。
- 房間 QR 顯示、App 內原生相機掃碼加入；Android 熱點 Wi-Fi 碼與房間碼的雙碼流程。
- 房間 payload／Wi-Fi 跳脫測試通過；Apple Vision 已獨立解碼中文 SSID 與特殊字元密碼；兩個完整遊戲程序經 QR payload 加入並開始對戰通過；iOS、Android 相機外掛已編譯通過。真實兩機相機掃碼仍需實機驗證。
- Android AAB、iOS Xcode 專案的匯出設定。
- 原創 App 圖示、App 內隱私說明及 Godot MIT 授權。
- 隱私權政策來源 `privacy.html`，目前只是本機檔案，尚未發布為公開網址。

## 尚需完成

- 真機驗證：iPhone 對 iPhone、Android 對 Android、iPhone 對 Android；同 Wi-Fi、Android 熱點、iPhone 個人熱點；拒絕權限、背景、斷線、重連、長時間遊玩、不同尺寸與安全區域。
- 發行品質：觸控手感、平衡與效能確認；目前沒有音效與自動發現，勿在商店文案聲稱有這些功能。
- Apple Developer 與 Play Console 開發者帳號、App 記錄、簽章、有效上傳憑證。Android AAB 必須用正式 upload key；iOS 必須使用自己的 Team／provisioning。不要將私鑰或密碼放入儲存庫。
- TestFlight／Play 測試軌，與帳號適用的測試、身分驗證要求。
- 真實裝置或模擬器截圖、商店描述、年齡分級、資料安全問卷、支援與隱私政策公開網址。隱私政策文字需由發行者確認實際版本一致。
- 確認輸出 App 的圖示、版本號、所有必要權限與 iOS privacy manifest；Android 測試 APK 的原生函式庫 LOAD segment 與 ZIP 對齊已通過 16 KB 檢查，正式 AAB 仍需在發行前重查。

## 商店文字草稿

名稱：陀螺對撞戰

簡介：畫圈蓄力，與朋友來一場陀螺對撞。

描述：手指在螢幕上快速畫圈，放手發射陀螺！選擇平衡、攻擊、防禦或持久型，在標準盤、深碗與平盤中挑戰電腦。踩中加速、跳躍與吸收轉速的機關，將對手擊出盤外，或維持旋轉到最後。同 Wi-Fi 或手機熱點支援雙人對戰，不需要網際網路伺服器。

審查備註：單人模式可離線遊玩。雙人模式需要兩台安裝相同版本的裝置，連上同一個 Wi-Fi 或手機熱點；房主開房後，第二台輸入房主 IP 加入。區域網路權限只供雙人對戰使用，Android 熱點功能另外使用系統所需權限。遊戲切到背景會取消連線。沒有廣告、帳號、分析或追蹤 SDK。

## 官方要求（2026-12-30 查核）

- Apple 自 2026-04-28 起要求至少以 Xcode 26／iOS 26 SDK 建置：https://developer.apple.com/support/upcoming-requirements/requirement-20260428a/
- Google Play 新 App／更新要求 target Android 16／API 36：https://developer.android.com/google/play/requirements/target-sdk
- Godot Android 匯出與正式簽章：https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html
- Godot iOS 匯出與 Xcode：https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_ios.html
- Apple 審查規範：https://developer.apple.com/app-store/review/guidelines/

商店政策會更新，正式上傳當日應重新確認。編譯通過不等於通過審查。

## 加入方連線跳動修正

同步從 20 Hz 提高到 30 Hz，加入方加入快照緩衝、逐畫面插值與最多 50 ms 的短時預測；高速旋轉使用連續角度，避免最短角度插值造成反轉。權威物理與勝負不變。

抖動／每九包丟一包的確定性回放：241 個呈現幀中有 232 幀持續移動，最大位置步距 0.00333。兩個完整原生程序：加入方從 37 個戰況快照呈現 144 次移動畫面。這些是本機測試結果；真實手機熱點上的平順度仍需重新安裝後比較。

## 雙向蓄力旋轉同步

修正先前僅在自己的手機顯示蓄力旋轉的問題。加入方每秒最多傳送 30 次蓄力角度、手勢序號與陀螺選擇，房主的蓄力預覽隨戰況快照送給加入方。對方旋轉使用平滑過渡，本機手勢不等待回傳；舊回合蓄力封包不會套用到新回合。兩個完整遊戲程序已驗證雙向可見的旋轉方向與陀螺種類。

連線／房間 QR 版本升為 2，兩台需重新安裝並開新房間；不可沿用舊版房間碼。

## Web 物理對齊與場地框定

手機版改用 Web 60 FPS 基準的六段細分與相同碰撞／機關順序，補上強碰撞停頓、隨機撞擊強度、出界後持續位移與翻落；加入方同步停頓與翻落。以原始 Web 函式產生的 24 組、192 個檢查點比對通過。三種場地盤緣固定於相同畫面位置，並校正畫圈中心；手機、長螢幕與平板比例的切換測試通過。
