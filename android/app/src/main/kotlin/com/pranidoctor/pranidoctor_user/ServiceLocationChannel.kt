package com.pranidoctor.pranidoctor_user

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** One foreground location fix, requested only when the customer taps the location button. */
class ServiceLocationChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private val manager = requireNotNull(activity.getSystemService(LocationManager::class.java))
    private val handler = Handler(Looper.getMainLooper())
    private var pending: MethodChannel.Result? = null
    private var listener: LocationListener? = null

    /** The best reading seen so far. Indoors GPS alone often never answers, so a coarser network
     *  fix is returned rather than nothing at all. */
    private var best: Location? = null

    private val timeout = Runnable {
        val fix = best
        if (fix == null) finish(null, "LOCATION_TIMEOUT") else finish(fixOf(fix), null)
    }
    private val requestCode = 4218

    init {
        MethodChannel(messenger, "pranidoctor/service-location").setMethodCallHandler { call, result ->
            if (call.method != "current") result.notImplemented()
            else if (pending != null) result.error("LOCATION_BUSY", "Location request already active", null)
            else {
                pending = result
                if (has(Manifest.permission.ACCESS_FINE_LOCATION) || has(Manifest.permission.ACCESS_COARSE_LOCATION)) {
                    requestFix()
                } else {
                    activity.requestPermissions(arrayOf(Manifest.permission.ACCESS_FINE_LOCATION,
                        Manifest.permission.ACCESS_COARSE_LOCATION), requestCode)
                }
            }
        }
    }

    private fun has(permission: String) = activity.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    fun onPermissionResult(code: Int) {
        if (code != requestCode) return
        if (has(Manifest.permission.ACCESS_FINE_LOCATION) || has(Manifest.permission.ACCESS_COARSE_LOCATION)) requestFix()
        else finish(null, "LOCATION_DENIED")
    }

    /**
     * Asks GPS and the network together and keeps the first good fix. Waiting for GPS alone fails
     * indoors, which is exactly where a customer is standing when they tap the button.
     */
    @Suppress("DEPRECATION", "MissingPermission")
    private fun requestFix() {
        try {
            val providers = ArrayList<String>(2)
            if (has(Manifest.permission.ACCESS_FINE_LOCATION) && manager.isProviderEnabled(LocationManager.GPS_PROVIDER)) {
                providers.add(LocationManager.GPS_PROVIDER)
            }
            if (manager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)) {
                providers.add(LocationManager.NETWORK_PROVIDER)
            }
            if (providers.isEmpty()) {
                val anyEnabled = manager.isProviderEnabled(LocationManager.GPS_PROVIDER) ||
                    manager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)
                finish(null, if (anyEnabled) "LOCATION_DENIED" else "LOCATION_DISABLED")
                return
            }
            val callback = object : LocationListener {
                override fun onLocationChanged(location: Location) {
                    val previous = best
                    if (previous == null || location.accuracy < previous.accuracy) best = location
                    if (location.accuracy <= GOOD_ENOUGH_ACCURACY_M) finish(fixOf(location), null)
                }
                override fun onProviderDisabled(provider: String) {}
                override fun onProviderEnabled(provider: String) {}
                override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
            }
            listener = callback
            for (provider in providers) {
                try {
                    manager.requestLocationUpdates(provider, 0L, 0f, callback, Looper.getMainLooper())
                } catch (_: Exception) {
                    // One provider refusing is not a failure: the other may still answer.
                }
            }
            val known = providers.firstNotNullOfOrNull { provider ->
                try { manager.getLastKnownLocation(provider) } catch (_: Exception) { null }
            }
            if (known != null) best = known
            handler.postDelayed(timeout, TIMEOUT_MS)
        } catch (_: Exception) { finish(null, "LOCATION_UNAVAILABLE") }
    }

    private fun fixOf(location: Location): Map<String, Double> = mapOf(
        "lat" to location.latitude,
        "lng" to location.longitude,
        "accuracyM" to location.accuracy.toDouble(),
    )

    private fun finish(value: Map<String, Double>?, error: String?) {
        handler.removeCallbacks(timeout)
        listener?.let { try { manager.removeUpdates(it) } catch (_: Exception) {} }
        listener = null
        best = null
        val result = pending ?: return
        pending = null
        if (error == null) result.success(value) else result.error(error, "Location unavailable", null)
    }

    fun close() { finish(null, "LOCATION_CANCELLED") }

    private companion object {
        const val TIMEOUT_MS = 20_000L
        /** A fix this good is worth returning at once; a worse one waits for a better reading. */
        const val GOOD_ENOUGH_ACCURACY_M = 100f
    }
}
