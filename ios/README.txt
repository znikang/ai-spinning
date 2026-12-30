以 Xcode 開啟 AiSpinningRelease.xcodeproj。Bundle ID：com.znikang.aispinning。
Signing & Capabilities 選你的 Team，勾選 Automatically manage signing，選實體 iPhone 後按 Cmd+R。
遊戲來源：../native/project.godot。修改遊戲後，從 Godot 的 iOS preset 重新匯出到本目錄的 AiSpinningRelease.zip，會更新此處 Xcode 專案及遊戲 PCK。
官方 Godot 4.6.3 範本目前有 arm64 模擬器連結問題，請先用實體 iPhone。
