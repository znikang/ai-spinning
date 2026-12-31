# App Store 發行資料

版本 1.0.0（build 2），免費、無廣告／內購。商店名稱為「陀螺對撞戰」。文案、審查步驟及公開網址在 `metadata.zh-Hant.json`；審查聯絡資料留空，需由發行者提供。

## 本機正式封裝

在儲存庫根目錄執行 `./prepare-ios-release.sh`，使用 Xcode 中已登入的 Apple Team 自動簽章；輸出在 `build/app-store/`。此指令只 Archive 與匯出，不上傳或送審。不可用舊 build 1 的 IPA；檢查最新 PCK 已包含。

## 公開支援與隱私頁

`docs/` 是 GitHub Pages 靜態來源，以 main 分支的 /docs 發布。支援使用 GitHub Issues。必須確認 Pages URL 回傳正常 HTML 才填入 App Store Connect。

## 商店素材

圖示來源為 iOS asset catalog 的 Icon-1024.png，需無透明度。遊戲截圖需來自實際 iPhone／iPad 或可運行的 iOS 模擬器；Godot 桌面預覽不可標為 iOS 實機截圖。App 同時支援 iPhone／iPad，需依 Connect 要求提供 iPhone 大尺寸及 iPad 13 吋截圖。不得把錯誤或未完成畫面上傳。

## 提交前

選擇正確 build、免費價格、遊戲分類；填入隱私標籤、年齡問卷、審查聯絡資料與支援／隱私網址。帳號合約、地區發行與交易者聲明由帳號持有人依實際情況完成。採手動發行，通過審查後再決定發布時間。

官方依據（2026-12-31 查核）：
- https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-an-app
- https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications
- https://developer.apple.com/app-store/app-privacy-details/
