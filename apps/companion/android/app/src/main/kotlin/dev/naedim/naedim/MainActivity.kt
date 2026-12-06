package dev.naedim.naedim

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.net.wifi.WifiNetworkSpecifier
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var wifiCallback: ConnectivityManager.NetworkCallback? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dev.naedim/wifi")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "join" -> joinCameraWifi(
                        call.argument<String>("ssid") ?: "",
                        call.argument<String>("passphrase") ?: "",
                        result,
                    )
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * Joins the camera unit's access point as a local-only network and binds
     * this process to it. The access point has no internet, so Android keeps
     * mobile data as the default route for every other app. The system asks
     * the user to approve the network the first time; later joins are silent.
     */
    private fun joinCameraWifi(ssid: String, passphrase: String, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            result.error("unsupported", "Joining the camera Wi-Fi needs Android 10 or newer.", null)
            return
        }
        val manager = getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        wifiCallback?.let { runCatching { manager.unregisterNetworkCallback(it) } }

        val request = NetworkRequest.Builder()
            .addTransportType(NetworkCapabilities.TRANSPORT_WIFI)
            .removeCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
            .setNetworkSpecifier(
                WifiNetworkSpecifier.Builder()
                    .setSsid(ssid)
                    .setWpa2Passphrase(passphrase)
                    .build()
            )
            .build()

        val main = Handler(Looper.getMainLooper())
        var answered = false
        fun answer(ok: Boolean) = main.post {
            if (!answered) {
                answered = true
                result.success(ok)
            }
        }

        val callback = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) {
                manager.bindProcessToNetwork(network)
                answer(true)
            }

            override fun onUnavailable() = run { answer(false); Unit }

            override fun onLost(network: Network) {
                manager.bindProcessToNetwork(null)
            }
        }
        wifiCallback = callback
        try {
            manager.requestNetwork(request, callback, 20_000)
        } catch (e: SecurityException) {
            result.error("permission", "Wi-Fi permission is needed to reach the camera unit.", null)
        }
    }

    override fun onDestroy() {
        val manager = getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        wifiCallback?.let { runCatching { manager.unregisterNetworkCallback(it) } }
        runCatching { manager.bindProcessToNetwork(null) }
        super.onDestroy()
    }
}
