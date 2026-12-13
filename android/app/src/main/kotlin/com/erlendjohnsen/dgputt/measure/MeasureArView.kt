package com.erlendjohnsen.dgputt.measure

import android.app.Activity
import android.app.Application
import android.content.Context
import android.hardware.display.DisplayManager
import android.opengl.GLSurfaceView
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.View
import com.google.ar.core.ArCoreApk
import com.google.ar.core.Config
import com.google.ar.core.Session
import com.google.ar.core.exceptions.CameraNotAvailableException
import com.google.ar.core.exceptions.UnavailableDeviceNotCompatibleException
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

class MeasureArViewFactory(
    private val activity: Activity,
    private val messenger: BinaryMessenger,
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context?, viewId: Int, args: Any?): PlatformView =
        MeasureArView(activity, messenger, viewId)
}

/**
 * The Measure tool's Android AR view: owns the ARCore [Session], the
 * camera-permission and Google Play Services for AR install flows, and the
 * method channel the Dart `ArcoreMeasureBackend` drives (wire shapes in
 * `lib/services/measure_ar_codec.dart`).
 *
 * Session lifecycle follows the activity via
 * [Application.ActivityLifecycleCallbacks] - a platform view gets no
 * lifecycle of its own. ARCore relocalizes after resume; the Dart side
 * already warns about post-interruption misalignment from the app
 * lifecycle, mirroring iOS.
 */
class MeasureArView(
    private val activity: Activity,
    messenger: BinaryMessenger,
    viewId: Int,
) : PlatformView, MeasureArRenderer.Listener {

    private val channel = MethodChannel(messenger, "${MeasureArModule.VIEW_TYPE}_$viewId")
    private val mainHandler = Handler(Looper.getMainLooper())
    private val scene = MeasureScene()
    private val renderer = MeasureArRenderer(scene, this)
    private val glView = GLSurfaceView(activity)

    private var session: Session? = null
    private var sessionRunning = false
    private var installRequested = false
    private var permissionRequested = false
    private var startRequested = false
    private var failed = false
    private var disposed = false

    private val lifecycleCallbacks = object : Application.ActivityLifecycleCallbacks {
        override fun onActivityResumed(resumed: Activity) {
            if (resumed !== activity || disposed || failed) return
            updateDisplayRotation()
            if (!sessionRunning) {
                // Continue a pending permission grant or Play Services for
                // AR install round trip (never before the Dart side asked
                // to start - its event handler may not be installed yet).
                if (startRequested) startSessionFlow()
                return
            }
            try {
                session?.resume()
                glView.onResume()
            } catch (e: CameraNotAvailableException) {
                fail(REASON_CAMERA)
            } catch (e: Exception) {
                fail(REASON_ARCORE)
            }
        }

        override fun onActivityPaused(paused: Activity) {
            if (paused !== activity || disposed) return
            if (sessionRunning) {
                glView.onPause()
                session?.pause()
            }
        }

        override fun onActivityCreated(a: Activity, savedInstanceState: Bundle?) {}
        override fun onActivityStarted(a: Activity) {}
        override fun onActivityStopped(a: Activity) {}
        override fun onActivitySaveInstanceState(a: Activity, outState: Bundle) {}
        override fun onActivityDestroyed(a: Activity) {}
    }

    private val displayListener = object : DisplayManager.DisplayListener {
        override fun onDisplayChanged(displayId: Int) = updateDisplayRotation()
        override fun onDisplayAdded(displayId: Int) {}
        override fun onDisplayRemoved(displayId: Int) {}
    }

    init {
        glView.preserveEGLContextOnPause = true
        glView.setEGLContextClientVersion(2)
        glView.setEGLConfigChooser(8, 8, 8, 0, 16, 0)
        glView.setRenderer(renderer)
        glView.renderMode = GLSurfaceView.RENDERMODE_CONTINUOUSLY
        channel.setMethodCallHandler(::onMethodCall)
        activity.application.registerActivityLifecycleCallbacks(lifecycleCallbacks)
        displayManager().registerDisplayListener(displayListener, mainHandler)
        updateDisplayRotation()
        // The session starts on the Dart side's explicit "start" call, so
        // onReady/onSessionFailed cannot race its event-handler setup.
    }

    override fun getView(): View = glView

    override fun dispose() {
        if (disposed) return
        disposed = true
        activity.application.unregisterActivityLifecycleCallbacks(lifecycleCallbacks)
        displayManager().unregisterDisplayListener(displayListener)
        channel.setMethodCallHandler(null)
        teardownSession()
    }

    // ---- Session startup: permission → install → create ----

    private fun startSessionFlow() {
        if (disposed || failed || sessionRunning) return
        if (!MeasurePermissionBridge.hasCameraPermission(activity)) {
            if (permissionRequested) return
            permissionRequested = true
            MeasurePermissionBridge.requestCameraPermission(activity) { granted ->
                if (disposed) return@requestCameraPermission
                if (granted) startSessionFlow() else fail(REASON_CAMERA)
            }
            return
        }
        val status = try {
            ArCoreApk.getInstance().requestInstall(activity, !installRequested)
        } catch (e: UnavailableDeviceNotCompatibleException) {
            // The hardware itself fails ARCore's compatibility check - no
            // install prompt is coming, so this gets its own reason rather
            // than the "needs an update" copy.
            fail(REASON_DEVICE_INCOMPATIBLE)
            return
        } catch (e: Exception) {
            // Declined install or Play Store missing - an update/install
            // could still resolve this.
            fail(REASON_ARCORE)
            return
        }
        when (status) {
            // The Play Services for AR install/update UI is taking over;
            // onActivityResumed re-enters this flow afterwards.
            ArCoreApk.InstallStatus.INSTALL_REQUESTED -> installRequested = true
            ArCoreApk.InstallStatus.INSTALLED -> createSession()
        }
    }

    private fun createSession() {
        try {
            val session = Session(activity)
            session.configure(
                Config(session).apply {
                    planeFindingMode = Config.PlaneFindingMode.HORIZONTAL
                    focusMode = Config.FocusMode.AUTO
                    lightEstimationMode = Config.LightEstimationMode.DISABLED
                    // Depth hit tests (DepthPoint) are far more accurate
                    // than feature-point estimates on low-texture grass.
                    depthMode = if (
                        session.isDepthModeSupported(Config.DepthMode.AUTOMATIC)
                    ) {
                        Config.DepthMode.AUTOMATIC
                    } else {
                        Config.DepthMode.DISABLED
                    }
                    updateMode = Config.UpdateMode.BLOCKING
                },
            )
            this.session = session
            renderer.session = session
            session.resume()
            glView.onResume()
            sessionRunning = true
            sendEvent("onReady", null)
        } catch (e: SecurityException) {
            fail(REASON_CAMERA)
        } catch (e: CameraNotAvailableException) {
            fail(REASON_CAMERA)
        } catch (e: UnavailableDeviceNotCompatibleException) {
            fail(REASON_DEVICE_INCOMPATIBLE)
        } catch (e: Exception) {
            fail(REASON_ARCORE)
        }
    }

    private fun teardownSession() {
        val session = session ?: return
        this.session = null
        sessionRunning = false
        renderer.clearOriginAnchor()
        renderer.session = null
        glView.onPause()
        try {
            session.pause()
        } catch (_: Exception) {
        }
        session.close()
    }

    private fun fail(reason: String) {
        if (failed || disposed) return
        failed = true
        teardownSession()
        sendEvent("onSessionFailed", mapOf("reason" to reason))
    }

    private fun updateDisplayRotation() {
        @Suppress("DEPRECATION")
        renderer.onDisplayRotationChanged(activity.windowManager.defaultDisplay.rotation)
    }

    private fun displayManager(): DisplayManager =
        activity.getSystemService(Context.DISPLAY_SERVICE) as DisplayManager

    // ---- Channel bridge ----

    private fun sendEvent(method: String, arguments: Any?) {
        mainHandler.post {
            if (!disposed) channel.invokeMethod(method, arguments)
        }
    }

    override fun onTrackingChanged(state: String) =
        sendEvent("onTrackingChanged", mapOf("state" to state))

    override fun onPlaneChanged(plane: Map<String, Any?>) = sendEvent("onPlaneChanged", plane)

    override fun onPlaneRemoved(id: String) = sendEvent("onPlaneRemoved", mapOf("id" to id))

    override fun onSessionError() {
        mainHandler.post { fail(REASON_CAMERA) }
    }

    private fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "start" -> {
                startRequested = true
                startSessionFlow()
                result.success(null)
            }
            "getCameraPose" -> result.success(renderer.cameraPoseMatrix)
            "hitTestCenter" -> {
                if (!sessionRunning) {
                    result.success(emptyList<Any?>())
                    return
                }
                // Hit tests must run on the GL thread against the latest
                // frame; the reply hops back to the platform thread.
                glView.queueEvent {
                    val hits = renderer.hitTestCenter()
                    mainHandler.post { result.success(hits) }
                }
            }
            "setOriginAnchor" -> {
                if (!sessionRunning) {
                    result.success(null)
                    return
                }
                val args = call.arguments as Map<*, *>
                val position = doubles(args["position"])
                if (position == null || position.size < 3) {
                    result.success(null)
                    return
                }
                glView.queueEvent {
                    val anchored = try {
                        renderer.setOriginAnchor(position)
                    } catch (_: Exception) {
                        null
                    }
                    mainHandler.post { result.success(anchored) }
                }
            }
            "getOriginAnchor" -> {
                if (!sessionRunning) {
                    result.success(null)
                    return
                }
                glView.queueEvent {
                    val anchored = renderer.originAnchorPosition()
                    mainHandler.post { result.success(anchored) }
                }
            }
            "clearOriginAnchor" -> {
                glView.queueEvent { renderer.clearOriginAnchor() }
                result.success(null)
            }
            "addNode" -> {
                val args = call.arguments as Map<*, *>
                val geometry = args["geometry"] as Map<*, *>?
                scene.addNode(
                    name = args["name"] as String,
                    parent = args["parent"] as String?,
                    mesh = geometry?.let { MeasureScene.buildMesh(it) },
                    colorArgb = (geometry?.get("color") as Number?)?.toLong() ?: 0L,
                    alpha = (geometry?.get("alpha") as Number?)?.toDouble() ?: 1.0,
                    position = doubles(args["position"]),
                    transform = doubles(args["transform"]),
                    hidden = args["hidden"] as? Boolean ?: false,
                )
                result.success(null)
            }
            "setPosition" -> {
                val args = call.arguments as Map<*, *>
                doubles(args["position"])?.let {
                    scene.setPosition(args["name"] as String, it)
                }
                result.success(null)
            }
            "setTransform" -> {
                val args = call.arguments as Map<*, *>
                doubles(args["transform"])?.let {
                    scene.setTransform(args["name"] as String, it)
                }
                result.success(null)
            }
            "setHidden" -> {
                val args = call.arguments as Map<*, *>
                scene.setHidden(args["name"] as String, args["hidden"] as? Boolean ?: false)
                result.success(null)
            }
            "setMaterial" -> {
                val args = call.arguments as Map<*, *>
                scene.setMaterial(
                    name = args["name"] as String,
                    colorArgb = (args["color"] as Number).toLong(),
                    alpha = (args["alpha"] as Number).toDouble(),
                )
                result.success(null)
            }
            "updateNodes" -> {
                // One message for a whole batch of node changes. Absent keys
                // mean "leave this alone", matching the Dart seam.
                val args = call.arguments as Map<*, *>
                for (raw in args["updates"] as? List<*> ?: emptyList<Any?>()) {
                    val update = raw as? Map<*, *> ?: continue
                    val name = update["name"] as? String ?: continue
                    val transform = doubles(update["transform"])
                    if (transform != null) {
                        scene.setTransform(name, transform)
                    } else {
                        doubles(update["position"])?.let { scene.setPosition(name, it) }
                    }
                    val color = update["color"] as? Number
                    val alpha = update["alpha"] as? Number
                    if (color != null && alpha != null) {
                        scene.setMaterial(
                            name = name,
                            colorArgb = color.toLong(),
                            alpha = alpha.toDouble(),
                        )
                    }
                    (update["hidden"] as? Boolean)?.let { scene.setHidden(name, it) }
                }
                result.success(null)
            }
            "removeNode" -> {
                val args = call.arguments as Map<*, *>
                scene.removeNode(args["name"] as String)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    /** The codec delivers doubles as `List<Double>` or `double[]`. */
    private fun doubles(value: Any?): DoubleArray? = when (value) {
        null -> null
        is DoubleArray -> value
        is List<*> -> DoubleArray(value.size) { (value[it] as Number).toDouble() }
        else -> null
    }

    companion object {
        private const val REASON_CAMERA = "cameraPermission"
        private const val REASON_ARCORE = "arCoreUnavailable"
        private const val REASON_DEVICE_INCOMPATIBLE = "deviceIncompatible"
    }
}
