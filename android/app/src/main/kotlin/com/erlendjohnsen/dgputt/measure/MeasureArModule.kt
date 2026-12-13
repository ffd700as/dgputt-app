package com.erlendjohnsen.dgputt.measure

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.Log
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.google.ar.core.ArCoreApk
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Android side of the Measure tool's `com.dgputt/measure` channel (the
 * sibling of the ARKit handler in ios/Runner/AppDelegate.swift) plus the
 * registration of the AR platform view.
 */
object MeasureArModule {
    const val VIEW_TYPE = "com.dgputt/measure_ar_view"
    private const val TAG = "MeasureAr"

    // UNKNOWN_ERROR/UNKNOWN_TIMED_OUT (see checkArSupport) usually mean the
    // on-device compatibility list needs a network round trip to resolve -
    // slower than the isTransient warm-up case, so this budget is generous:
    // 40 attempts * 250 ms = up to 10 s before giving up and assuming
    // supported.
    private const val SUPPORT_CHECK_MAX_ATTEMPTS = 40
    private const val SUPPORT_CHECK_RETRY_MILLIS = 250L

    fun register(activity: Activity, flutterEngine: FlutterEngine) {
        flutterEngine.platformViewsController.registry.registerViewFactory(
            VIEW_TYPE,
            MeasureArViewFactory(activity, flutterEngine.dartExecutor.binaryMessenger),
        )
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.dgputt/measure",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "isARSupported" -> checkArSupport(activity, result)
                "openAppSettings" -> {
                    activity.startActivity(
                        Intent(
                            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.fromParts("package", activity.packageName, null),
                        ),
                    )
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    /**
     * True on ARCore-capable devices - including when Google Play Services
     * for AR still needs an install or update (the Measure screen prompts
     * for that on open), matching how iOS returns a clean bool.
     *
     * `checkAvailability()` is only immediately authoritative for devices
     * already in ARCore's locally bundled compatibility list. For anything
     * newer than that list (a freshly released phone, for example), it
     * resolves asynchronously against Google's servers:
     *  - UNKNOWN_CHECKING (`isTransient`) - that lookup is in flight.
     *  - UNKNOWN_ERROR / UNKNOWN_TIMED_OUT - the lookup didn't complete
     *    (typically no network yet). These are *not* `isTransient`, but
     *    they are not "unsupported" either - treating them as unsupported
     *    would false-negative a genuinely capable device on a slow or
     *    momentarily offline connection. So this polls through them the
     *    same as the transient case, and only falls back to optimistic
     *    (assume supported) if the check still hasn't resolved after
     *    [SUPPORT_CHECK_MAX_ATTEMPTS] - a real incompatibility is still
     *    caught cleanly later, when session creation in [MeasureArView]
     *    fails with `UnavailableDeviceNotCompatibleException` and shows
     *    the device-incompatible explainer (not the "needs an update"
     *    one). Only the definitive UNSUPPORTED_DEVICE_NOT_CAPABLE reports
     *    false here.
     */
    private fun checkArSupport(context: Context, result: MethodChannel.Result) {
        val handler = Handler(Looper.getMainLooper())

        fun poll(attempt: Int) {
            val availability = try {
                ArCoreApk.getInstance().checkAvailability(context)
            } catch (e: Exception) {
                Log.w(TAG, "checkAvailability threw, assuming unsupported", e)
                result.success(false)
                return
            }
            val unresolved = availability.isTransient ||
                availability == ArCoreApk.Availability.UNKNOWN_ERROR ||
                availability == ArCoreApk.Availability.UNKNOWN_TIMED_OUT
            if (unresolved && attempt < SUPPORT_CHECK_MAX_ATTEMPTS) {
                handler.postDelayed({ poll(attempt + 1) }, SUPPORT_CHECK_RETRY_MILLIS)
                return
            }
            val supported = when (availability) {
                ArCoreApk.Availability.SUPPORTED_INSTALLED,
                ArCoreApk.Availability.SUPPORTED_APK_TOO_OLD,
                ArCoreApk.Availability.SUPPORTED_NOT_INSTALLED,
                -> true
                ArCoreApk.Availability.UNSUPPORTED_DEVICE_NOT_CAPABLE -> false
                // Exhausted retries still unresolved: optimistic, not a
                // silent false negative - see the doc comment above.
                else -> true
            }
            Log.i(TAG, "isARSupported -> $supported (availability=$availability, attempt=$attempt)")
            result.success(supported)
        }
        poll(0)
    }
}

/**
 * Camera-permission round trip for the AR view. `MainActivity` forwards
 * `onRequestPermissionsResult` here because platform views cannot receive
 * it themselves.
 */
object MeasurePermissionBridge {
    private const val REQUEST_CODE = 0xD607
    private var pending: ((Boolean) -> Unit)? = null

    fun hasCameraPermission(context: Context): Boolean =
        ContextCompat.checkSelfPermission(context, Manifest.permission.CAMERA) ==
            PackageManager.PERMISSION_GRANTED

    fun requestCameraPermission(activity: Activity, callback: (Boolean) -> Unit) {
        if (hasCameraPermission(activity)) {
            callback(true)
            return
        }
        pending = callback
        ActivityCompat.requestPermissions(
            activity,
            arrayOf(Manifest.permission.CAMERA),
            REQUEST_CODE,
        )
    }

    /** Returns true when the result belonged to this bridge. */
    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode != REQUEST_CODE) return false
        val granted =
            grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        pending?.invoke(granted)
        pending = null
        return true
    }
}
