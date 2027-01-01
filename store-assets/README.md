# App Store 素材

來源是本專案原生遊戲的實際模型、場景與介面，以 Godot 4.6.3 渲染；不是 iOS 實機拍攝，也不是模擬器擷取。遊戲畫面保留現有 App 的比例、功能、對局狀態與字體。橫幅為使用同一組遊戲模型的宣傳構圖。

- 橫幅：3840×1646 PNG，主要圖案放在 Apple 指定中央安全區。
- 搜尋結果：3840×2560 PNG。
- iPhone 遊戲畫面：1179×2556，各三張。
- iPad 遊戲畫面：2064×2752，各三張。
- 所有圖片均為 RGB，沒有 alpha 透明度。

生成器在 native/tests/render_store_header.gd 與 render_store_screenshots.gd，匯出遊戲時 tests/* 排除。環境變數 SPINNING_STORE_HEADER 指定橫幅輸出；SPINNING_STORE_VARIANT=search 產生搜尋圖；SPINNING_STORE_SCREENSHOTS 指定遊戲畫面輸出資料夾。以 Godot 非 headless 模式執行 --path native --script tests/對應腳本.gd。

依據：
- https://developer.apple.com/help/app-store-connect/reference/app-information/creative-assets-specifications
- https://developer.apple.com/app-store/asset-best-practices/

審查聯絡人電話與 Email 只保留在 App Store Connect，不存於此資料夾。
