# QR / camera dependencies

- QR generator: Greaby/godot-qrcode-generator, commit 08f15cf0f0c643ee3bdf661a2c4c78cdc3084c7b, MIT. License: qrcode/LICENSE. Local changes: namespace class names; use reference counting for helpers; count UTF-8 bytes correctly in byte encoding.
- QRPlugin and NativeCameraPlugin: godot-mobile-plugins v1.1.1 (Godot 4.6), MIT. Licenses in addons/QRPlugin/LICENSE and addons/NativeCameraPlugin/LICENSE. Camera is used on iOS/Android; QRPlugin native decoder is used only on iOS. Local changes: remove unrelated rewrite dependency; disable Android ML Kit export; fix FrameInfo.is_grayscale() invocation; list iOS system frameworks.
- ZXing core 3.5.4: Apache 2.0, licenses/ZXing.txt. Used for offline Android frame decoding through SpinningHotspot.

Sources: https://github.com/Greaby/godot-qrcode-generator, https://github.com/godot-mobile-plugins/godot-qr, https://github.com/godot-mobile-plugins/godot-native-camera, https://github.com/zxing/zxing
