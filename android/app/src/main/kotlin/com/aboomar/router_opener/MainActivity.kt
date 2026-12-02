package com.aboomar.router_opener

import android.content.Context
import android.content.Intent
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import com.aboomar.routeropener.LegacyRouterProxy
import com.aboomar.routeropener.NetworkScanner
import com.aboomar.routeropener.UpdateDownloader
import com.aboomar.routeropener.UsbRouterInspector
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.net.Inet4Address
import javax.net.SocketFactory

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.aboomar.router_opener/native"
    private val EVENT_CHANNEL = "com.aboomar.router_opener/update_progress"

    private var proxy: LegacyRouterProxy? = null
    private var updateSink: EventChannel.EventSink? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    updateSink = events
                }

                override fun onCancel(arguments: Any?) {
                    updateSink = null
                }
            }
        )

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "startProxy" -> {
                    val host = call.argument<String>("host") ?: "192.168.1.1"
                    try {
                        if (proxy == null) {
                            proxy = LegacyRouterProxy()
                        }
                        val routerSf = findRouterSocketFactory()
                        proxy?.setNetworkSocketFactory(routerSf)
                        proxy?.setTargetHost(host)
                        val port = proxy?.start() ?: 0
                        result.success(mapOf("port" to port, "url" to "http://127.0.0.1:$port/"))
                    } catch (e: Exception) {
                        result.error("PROXY_ERROR", e.message, null)
                    }
                }

                "getWifiInfo" -> {
                    result.success(readRouterNetworkInfo())
                }

                "scanDevices" -> {
                    val gateway = call.argument<String>("gateway") ?: "192.168.1.1"
                    val selfIp = call.argument<String>("selfIp") ?: ""
                    Thread {
                        val routerSf = findRouterSocketFactory()
                        val list = NetworkScanner.scanSubnet(gateway, selfIp, routerSf)
                        mainHandler.post { result.success(list) }
                    }.start()
                }

                "listUsbOtg" -> {
                    result.success(UsbRouterInspector.listUsbDevices(this))
                }

                "requestUsbPermission" -> {
                    val devName = call.argument<String>("deviceName") ?: ""
                    result.success(UsbRouterInspector.requestUsbPermission(this, devName))
                }

                "sendUsbAtCommand" -> {
                    val devName = call.argument<String>("deviceName") ?: ""
                    val cmd = call.argument<String>("command") ?: "ATI"
                    Thread {
                        val resp = UsbRouterInspector.sendAtCommand(this, devName, cmd)
                        mainHandler.post { result.success(resp) }
                    }.start()
                }

                "inspectRouterDeep" -> {
                    val host = call.argument<String>("host") ?: "192.168.1.1"
                    Thread {
                        val routerSf = findRouterSocketFactory()
                        val info = UsbRouterInspector.inspectRouterDeep(host, routerSf)
                        mainHandler.post { result.success(info) }
                    }.start()
                }

                "httpGetViaInternet" -> {
                    val url = call.argument<String>("url") ?: ""
                    Thread {
                        try {
                            val downloader = UpdateDownloader(this)
                            val body = downloader.httpGet(url)
                            mainHandler.post { result.success(body) }
                        } catch (e: Exception) {
                            mainHandler.post { result.error("HTTP_ERR", e.message, null) }
                        }
                    }.start()
                }

                "downloadUpdate" -> {
                    val url = call.argument<String>("url") ?: ""
                    val fileName = call.argument<String>("fileName") ?: "update.apk"
                    val downloader = UpdateDownloader(this)
                    downloader.downloadApk(url, fileName, object : UpdateDownloader.ProgressListener {
                        override fun onProgress(percent: Int, status: String, filePath: String) {
                            updateSink?.success(
                                mapOf("percent" to percent, "status" to status, "filePath" to filePath)
                            )
                        }

                        override fun onError(error: String) {
                            updateSink?.success(
                                mapOf("percent" to -1, "status" to "error", "error" to error)
                            )
                        }
                    })
                    result.success(true)
                }

                "installApk" -> {
                    val path = call.argument<String>("filePath") ?: ""
                    val started = UpdateDownloader.installApk(this, path)
                    result.success(started)
                }

                "getAppInfo" -> {
                    try {
                        val pInfo = packageManager.getPackageInfo(packageName, 0)
                        val vCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                            pInfo.longVersionCode.toInt()
                        } else {
                            @Suppress("DEPRECATION")
                            pInfo.versionCode
                        }
                        result.success(
                            mapOf(
                                "packageName" to packageName,
                                "versionName" to (pInfo.versionName ?: "3.0.0"),
                                "versionCode" to vCode
                            )
                        )
                    } catch (e: Exception) {
                        result.success(
                            mapOf(
                                "packageName" to packageName,
                                "versionName" to "3.0.0",
                                "versionCode" to 3
                            )
                        )
                    }
                }

                "shareText" -> {
                    val text = call.argument<String>("text") ?: ""
                    val shareIntent = Intent(Intent.ACTION_SEND).apply {
                        type = "text/plain"
                        putExtra(Intent.EXTRA_TEXT, text)
                    }
                    startActivity(Intent.createChooser(shareIntent, "مشاركة عبر"))
                    result.success(true)
                }

                "openUrl" -> {
                    val url = call.argument<String>("url") ?: ""
                    val viewIntent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
                    startActivity(viewIntent)
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        }
    }

    private fun findRouterSocketFactory(): SocketFactory? {
        return try {
            val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager ?: return null
            // Prefer USB OTG Ethernet first if attached, then Wi-Fi
            var wifiSf: SocketFactory? = null
            for (net in cm.allNetworks) {
                val caps = cm.getNetworkCapabilities(net) ?: continue
                if (caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET)) {
                    return net.socketFactory
                }
                if (caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) && wifiSf == null) {
                    wifiSf = net.socketFactory
                }
            }
            wifiSf
        } catch (_: Exception) {
            null
        }
    }

    private fun readRouterNetworkInfo(): Map<String, Any> {
        var gateway = "192.168.1.1"
        var selfIp = ""
        var ssid = "Wi-Fi"
        var rssi = 0
        var linkSpeed = 0
        var freq = 0
        var connType = "Wi-Fi"

        try {
            val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            if (cm != null) {
                var chosenNet: android.net.Network? = null
                for (net in cm.allNetworks) {
                    val caps = cm.getNetworkCapabilities(net) ?: continue
                    if (caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET)) {
                        chosenNet = net
                        connType = "كابل OTG / Ethernet"
                        ssid = "اتصال سلكي OTG"
                        break
                    }
                    if (caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) && chosenNet == null) {
                        chosenNet = net
                        connType = "Wi-Fi"
                    }
                }
                if (chosenNet != null) {
                    val lp = cm.getLinkProperties(chosenNet)
                    if (lp != null) {
                        for (route in lp.routes) {
                            val gw = route.gateway
                            if (route.isDefaultRoute && gw is Inet4Address && !gw.isAnyLocalAddress) {
                                gateway = gw.hostAddress ?: gateway
                            }
                        }
                        for (la in lp.linkAddresses) {
                            val addr = la.address
                            if (addr is Inet4Address && !addr.isLoopbackAddress) {
                                selfIp = addr.hostAddress ?: ""
                            }
                        }
                    }
                }
            }
        } catch (_: Exception) {
        }

        if (connType == "Wi-Fi") {
            try {
                val wm = applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
                val info = wm?.connectionInfo
                if (info != null) {
                    val rawSsid = info.ssid ?: ""
                    if (rawSsid.isNotEmpty() && rawSsid != "<unknown ssid>") {
                        ssid = rawSsid.trim('"')
                    }
                    rssi = info.rssi
                    linkSpeed = info.linkSpeed
                    freq = info.frequency
                }
            } catch (_: Exception) {
            }
        }

        return mapOf(
            "gateway" to gateway,
            "selfIp" to selfIp,
            "ssid" to ssid,
            "rssi" to rssi,
            "linkSpeed" to linkSpeed,
            "frequency" to freq,
            "connType" to connType
        )
    }

    override fun onDestroy() {
        proxy?.stop()
        super.onDestroy()
    }
}
