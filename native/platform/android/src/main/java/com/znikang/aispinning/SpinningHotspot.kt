package com.znikang.aispinning

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.net.wifi.WifiManager
import android.net.wifi.SoftApConfiguration
import com.google.zxing.*
import com.google.zxing.common.HybridBinarizer
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import android.os.Build
import android.os.Handler
import android.os.Looper
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot

/** ai-fight's LocalOnlyHotspot flow, adapted to a native Godot plugin. */
class SpinningHotspot(godot: Godot) : GodotPlugin(godot) {
    private val permissionRequest = 28741
    @Volatile private var reservation: WifiManager.LocalOnlyHotspotReservation? = null
    private var starting = false
    private var generation = 0
    private var foreground = true
    private var ssid = ""
    private var passphrase = ""
    private var security = "wpa2"
    private val qrExecutor = Executors.newSingleThreadExecutor()
    private val qrBusy = AtomicBoolean(false)

    override fun getPluginName() = "SpinningHotspot"
    override fun getPluginSignals() = setOf(
        SignalInfo("hotspot_ready", String::class.java, String::class.java, String::class.java),
        SignalInfo("qr_scanned", String::class.java, Int::class.javaObjectType),
        SignalInfo("hotspot_error", String::class.java)
    )

    @UsedByGodot fun is_active(): Boolean = reservation != null

    @UsedByGodot fun start_hotspot() {
        val current = activity ?: return
        current.runOnUiThread {
            if (reservation != null) {
                emitSignal("hotspot_ready", ssid, passphrase, security)
                return@runOnUiThread
            }
            if (starting) return@runOnUiThread
            val permission = if (Build.VERSION.SDK_INT >= 33) Manifest.permission.NEARBY_WIFI_DEVICES
                             else Manifest.permission.ACCESS_FINE_LOCATION
            if (current.checkSelfPermission(permission) != PackageManager.PERMISSION_GRANTED) {
                val permissions = if (Build.VERSION.SDK_INT >= 33) arrayOf(permission)
                                  else arrayOf(Manifest.permission.ACCESS_COARSE_LOCATION, permission)
                current.requestPermissions(permissions, permissionRequest)
            } else open()
        }
    }

    override fun onMainRequestPermissionsResult(code: Int, permissions: Array<out String>, results: IntArray) {
        if (code != permissionRequest) return
        if (results.isNotEmpty() && results.all { it == PackageManager.PERMISSION_GRANTED }) open()
        else emitSignal("hotspot_error", "未允許熱點權限；仍可使用同一個 Wi-Fi 對戰")
    }

    @Suppress("DEPRECATION")
    private fun open() {
        val current = activity ?: return
        val manager = current.applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
        starting = true
        val attempt = ++generation
        try {
            manager.startLocalOnlyHotspot(object : WifiManager.LocalOnlyHotspotCallback() {
                override fun onStarted(value: WifiManager.LocalOnlyHotspotReservation) {
                    if (!foreground || attempt != generation) {
                        value.close()
                        return
                    }
                    reservation = value
                    starting = false
                    if (Build.VERSION.SDK_INT >= 30) {
                        security = if (value.softApConfiguration.securityType == SoftApConfiguration.SECURITY_TYPE_WPA3_SAE) "sae" else "wpa2"
                        ssid = value.softApConfiguration.ssid ?: ""
                        passphrase = value.softApConfiguration.passphrase ?: ""
                    } else {
                        security = "wpa2"
                        ssid = value.wifiConfiguration?.SSID?.trim('"') ?: ""
                        passphrase = value.wifiConfiguration?.preSharedKey?.trim('"') ?: ""
                    }
                    emitSignal("hotspot_ready", ssid, passphrase, security)
                }
                override fun onFailed(reason: Int) {
                    starting = false
                    emitSignal("hotspot_error", when (reason) {
                        ERROR_INCOMPATIBLE_MODE -> "請先關掉系統個人熱點／網路共用再重試"
                        ERROR_TETHERING_DISALLOWED -> "這支手機不允許開熱點，請改用同一個 Wi-Fi"
                        ERROR_NO_CHANNEL -> "無可用 Wi-Fi 頻道，請稍後重試"
                        else -> "熱點開啟失敗（$reason）"
                    })
                }
                override fun onStopped() {
                    reservation = null
                    starting = false
                    emitSignal("hotspot_error", "熱點已停止，請重新開房")
                }
            }, Handler(Looper.getMainLooper()))
        } catch (_: SecurityException) {
            starting = false
            emitSignal("hotspot_error", "請允許熱點權限；Android 12 以下還需要開啟系統定位")
        } catch (_: IllegalStateException) {
            starting = false
            emitSignal("hotspot_error", "熱點正在開啟中，請稍後再試")
        }
    }

    @UsedByGodot fun stop_hotspot() {
        activity?.runOnUiThread {
            generation++
            runCatching { reservation?.close() }
            reservation = null
            starting = false
            ssid = ""
            passphrase = ""
        }
    }
    override fun onMainPause() { foreground = false; stop_hotspot() }
    override fun onMainResume() { foreground = true }
    @UsedByGodot fun decode_qr(rgba: ByteArray, width: Int, height: Int, generation: Int) {
        if (width <= 0 || height <= 0 || width.toLong() * height > 4_000_000 || rgba.size.toLong() != width.toLong() * height * 4) {
            emitSignal("qr_scanned", "", generation)
            return
        }
        if (!qrBusy.compareAndSet(false, true)) {
            emitSignal("qr_scanned", "", generation)
            return
        }
        qrExecutor.execute {
            var result = ""
            try {
                val pixels = IntArray(width * height)
                for (i in pixels.indices) {
                    val offset = i * 4
                    pixels[i] = ((rgba[offset].toInt() and 255) shl 16) or
                        ((rgba[offset + 1].toInt() and 255) shl 8) or (rgba[offset + 2].toInt() and 255)
                }
                val reader = MultiFormatReader()
                reader.setHints(mapOf(DecodeHintType.POSSIBLE_FORMATS to listOf(BarcodeFormat.QR_CODE), DecodeHintType.TRY_HARDER to true, DecodeHintType.CHARACTER_SET to "UTF-8"))
                result = reader.decodeWithState(BinaryBitmap(HybridBinarizer(RGBLuminanceSource(width, height, pixels)))).text
                reader.reset()
            } catch (_: ReaderException) {
                // No code in this frame. The game will submit the next frame.
            } catch (_: RuntimeException) {
                // Invalid frames must not crash the game.
            } finally {
                qrBusy.set(false)
                emitSignal("qr_scanned", result, generation)
            }
        }
    }
    override fun onMainDestroy() { stop_hotspot(); qrExecutor.shutdownNow() }
}
