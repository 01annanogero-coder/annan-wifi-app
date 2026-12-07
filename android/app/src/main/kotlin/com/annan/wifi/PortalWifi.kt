package com.annan.wifi

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.net.wifi.WifiConfiguration
import android.net.wifi.WifiManager
import android.net.wifi.WifiNetworkSpecifier
import android.net.wifi.WifiNetworkSuggestion
import android.os.Build
import android.os.Handler
import android.os.Looper
import java.net.HttpURLConnection
import java.net.URL
import kotlin.concurrent.thread

/**
 * Joins the hotspot with as few taps as Android allows.
 *
 * Android 10+ has no public API to silently save and join a network. The
 * supported flow is a WifiNetworkSpecifier request: Android itself shows a
 * "Connect to ANNAN-WiFi?" dialog, so the guest still never types the
 * password. The app then binds its process to that network so the WebView can
 * reach the LAN portal even when mobile data is the phone's default route.
 */
class PortalWifi(
    private val activity: Activity,
    private val emit: (String, Map<String, Any?>) -> Unit,
) {
    companion object {
        private const val PREFS = "annan_wifi"
        private const val KEY_PORTAL = "portal_url"
        private const val DEFAULT_PORTAL = "http://192.168.137.1:8080"
        private const val REQUEST_TIMEOUT_MS = 120_000
    }

    private val cm = activity.getSystemService(ConnectivityManager::class.java)
    private val wm = activity.applicationContext.getSystemService(WifiManager::class.java)
    private val prefs = activity.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    private val main = Handler(Looper.getMainLooper())

    private var callback: ConnectivityManager.NetworkCallback? = null
    private var bound: Network? = null

    @Volatile
    private var connecting = false

    fun status(): Map<String, Any?> {
        val caps = cm.activeNetwork?.let { cm.getNetworkCapabilities(it) }
        val wifiActive = caps?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true
        return mapOf(
            // A process bound to a WifiNetworkSpecifier network is online over
            // Wi-Fi even when the system default route is still mobile data.
            "onWifi" to (wifiActive || bound != null),
            "metered" to cm.isActiveNetworkMetered,
            "validated" to (caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED) == true),
            "bound" to (bound != null),
            "connecting" to connecting,
        )
    }

    fun setPortalUrl(url: String) {
        val clean = url.trim().trimEnd('/')
        if (clean.isNotEmpty()) prefs.edit().putString(KEY_PORTAL, clean).apply()
    }

    private fun portalUrl(): String = prefs.getString(KEY_PORTAL, DEFAULT_PORTAL) ?: DEFAULT_PORTAL

    /** Fast reachability check against the portal's /api/ping. */
    fun probePortal(timeoutMs: Int = 2000): Boolean {
        return try {
            val conn = URL("${portalUrl()}/api/ping").openConnection() as HttpURLConnection
            conn.connectTimeout = timeoutMs
            conn.readTimeout = timeoutMs
            conn.requestMethod = "GET"
            conn.setRequestProperty("Accept", "application/json")
            val code = conn.responseCode
            conn.inputStream?.use { it.readBytes() }
            conn.disconnect()
            code == 200
        } catch (_: Exception) {
            false
        }
    }

    fun connect(ssid: String, password: String) {
        if (ssid.isBlank()) {
            fail("no_network")
            return
        }
        if (connecting) return
        connecting = true
        thread(name = "annan-wifi-connect") {
            if (probePortal()) {
                main.post {
                    connecting = false
                    succeeded(ssid)
                }
                return@thread
            }

            if (Build.VERSION.SDK_INT >= 29) {
                // Preferred: a suggestion becomes a normal saved network, so
                // the whole phone (not just this app) is online, it re-joins
                // by itself later, and its MAC/address stay stable. Android
                // shows one "Allow suggested networks?" prompt.
                val suggested = runCatching { addSuggestion(ssid, password) }.getOrDefault(false)
                if (suggested && waitForPortal(6_000)) {
                    main.post {
                        connecting = false
                        succeeded(ssid)
                    }
                    return@thread
                }
                // Fallback: app-scoped temporary network with the system
                // "Connect to device" dialog. Works even if suggestions are
                // refused or the OS is slow to associate.
                main.post { connectSpecifier(ssid, password) }
            } else {
                main.post { connectLegacy(ssid, password) }
            }
        }
    }

    private fun addSuggestion(ssid: String, password: String): Boolean {
        if (password.length < 8) return false
        val suggestion = WifiNetworkSuggestion.Builder()
            .setSsid(ssid)
            .setWpa2Passphrase(password)
            .build()
        val status = wm.addNetworkSuggestions(listOf(suggestion))
        // STATUS_OK or STATUS_NETWORK_SUGGESTIONS_ERROR_ADD_DUPLICATE both mean
        // the network is already suggested.
        return status == WifiManager.STATUS_NETWORK_SUGGESTIONS_SUCCESS ||
            status == WifiManager.STATUS_NETWORK_SUGGESTIONS_ERROR_ADD_DUPLICATE
    }

    private fun waitForPortal(timeoutMs: Int): Boolean {
        val deadline = System.currentTimeMillis() + timeoutMs
        while (System.currentTimeMillis() < deadline) {
            if (probePortal(1200)) return true
            Thread.sleep(1500)
        }
        return false
    }

    @SuppressLint("MissingPermission")
    private fun connectSpecifier(ssid: String, password: String) {
        try {
            val builder = WifiNetworkSpecifier.Builder().setSsid(ssid)
            if (password.isNotEmpty()) builder.setWpa2Passphrase(password)
            val request = NetworkRequest.Builder()
                .addTransportType(NetworkCapabilities.TRANSPORT_WIFI)
                .setNetworkSpecifier(builder.build())
                .build()

            callback?.let { runCatching { cm.unregisterNetworkCallback(it) } }
            val cb = object : ConnectivityManager.NetworkCallback() {
                override fun onAvailable(network: Network) {
                    connecting = false
                    runCatching { cm.bindProcessToNetwork(network) }
                    bound = network
                    succeeded(ssid)
                }

                override fun onUnavailable() {
                    connecting = false
                    fail("cancelled")
                }

                override fun onLost(network: Network) {
                    if (network == bound) {
                        bound = null
                        runCatching { cm.bindProcessToNetwork(null) }
                        emitOnMain("wifi", mapOf("connected" to false, "reason" to "lost"))
                    }
                }
            }
            callback = cb
            cm.requestNetwork(request, cb, REQUEST_TIMEOUT_MS)
        } catch (e: Exception) {
            connecting = false
            fail(e.message ?: "connect_failed")
        }
    }

    @Suppress("DEPRECATION")
    @SuppressLint("MissingPermission")
    private fun connectLegacy(ssid: String, password: String) {
        if (activity.checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            connecting = false
            fail("permission")
            return
        }
        try {
            val config = WifiConfiguration().apply {
                SSID = "\"$ssid\""
                if (password.isEmpty()) {
                    allowedKeyManagement.set(WifiConfiguration.KeyMgmt.NONE)
                } else {
                    preSharedKey = "\"$password\""
                    allowedKeyManagement.set(WifiConfiguration.KeyMgmt.WPA_PSK)
                }
            }
            val id = wm.addNetwork(config)
            if (id == -1) {
                connecting = false
                fail("not_found")
                return
            }
            wm.disconnect()
            wm.enableNetwork(id, true)
            wm.reconnect()
            thread(name = "annan-wifi-legacy") {
                repeat(30) {
                    if (probePortal(1200)) {
                        main.post {
                            connecting = false
                            succeeded(ssid)
                        }
                        return@thread
                    }
                    Thread.sleep(1000)
                }
                main.post {
                    connecting = false
                    fail("timeout")
                }
            }
        } catch (e: Exception) {
            connecting = false
            fail(e.message ?: "connect_failed")
        }
    }

    fun disconnect() {
        callback?.let { runCatching { cm.unregisterNetworkCallback(it) } }
        callback = null
        bound = null
        connecting = false
        runCatching { cm.bindProcessToNetwork(null) }
    }

    fun release() = disconnect()

    private fun succeeded(ssid: String) {
        emitOnMain(
            "wifi",
            mapOf("connected" to true, "ssid" to ssid, "portal" to portalUrl()),
        )
    }

    private fun fail(reason: String) {
        emitOnMain("wifi", mapOf("connected" to false, "reason" to reason))
    }

    private fun emitOnMain(type: String, data: Map<String, Any?>) {
        main.post { emit(type, data) }
    }
}
