package com.erlendjohnsen.dgputt.measure

import android.opengl.GLES11Ext
import android.opengl.GLES20
import android.opengl.GLSurfaceView
import android.opengl.GLUtils
import android.opengl.Matrix
import com.google.ar.core.Anchor
import com.google.ar.core.Camera
import com.google.ar.core.Coordinates2d
import com.google.ar.core.DepthPoint
import com.google.ar.core.Frame
import com.google.ar.core.Plane
import com.google.ar.core.Point
import com.google.ar.core.Pose
import com.google.ar.core.Session
import com.google.ar.core.TrackingState
import com.google.ar.core.exceptions.CameraNotAvailableException
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.FloatBuffer
import javax.microedition.khronos.egl.EGLConfig
import javax.microedition.khronos.opengles.GL10
import kotlin.math.max

/**
 * GLES2 renderer for the Measure AR view: the ARCore camera background
 * plus the [MeasureScene] nodes drawn unlit (constant color, double-sided,
 * alpha-blended) - the same look as the SceneKit constant-lighting
 * materials on iOS.
 *
 * Also owns the per-frame ARCore bookkeeping that must happen on the GL
 * thread: `session.update()`, plane diffing for the Dart-side anchor
 * events, tracking-state changes, the cached display-oriented camera pose,
 * and screen-center hit tests (invoked via `GLSurfaceView.queueEvent`).
 */
class MeasureArRenderer(
    private val scene: MeasureScene,
    private val listener: Listener,
) : GLSurfaceView.Renderer {

    /** All methods are called on the GL thread. */
    interface Listener {
        fun onTrackingChanged(state: String)
        fun onPlaneChanged(plane: Map<String, Any?>)
        fun onPlaneRemoved(id: String)
        fun onSessionError()
    }

    @Volatile
    var session: Session? = null

    /** Latest display-oriented camera pose, column-major; null until known. */
    @Volatile
    var cameraPoseMatrix: DoubleArray? = null
        private set

    @Volatile
    private var displayRotation: Int = 0

    private var latestFrame: Frame? = null
    private var originAnchor: Anchor? = null
    private var viewportWidth = 1
    private var viewportHeight = 1

    @Volatile
    private var viewportChanged = false
    private var textureId = 0
    private var frameCount = 0

    // Plane bookkeeping for anchor events; GL thread only.
    private val planeIds = HashMap<Plane, String>()
    private val sentPlanes = HashMap<String, SentPlane>()
    private var nextPlaneId = 0
    private var lastTrackingState: String? = null
    private var sessionErrorSent = false

    private class SentPlane(val center: FloatArray, val extent: Float)

    // ---- Shader state ----

    private var backgroundProgram = 0
    private var backgroundPosition = 0
    private var backgroundTexCoord = 0
    private var colorProgram = 0
    private var colorPosition = 0
    private var colorMvp = 0
    private var colorColor = 0
    private var textProgram = 0
    private var textPosition = 0
    private var textTexCoord = 0
    private var textMvp = 0
    private var textColor = 0

    private val backgroundQuad: FloatBuffer = direct(
        floatArrayOf(-1f, -1f, 1f, -1f, -1f, 1f, 1f, 1f),
    )
    private val backgroundTexCoords: FloatBuffer = direct(FloatArray(8))

    private val viewMatrix = FloatArray(16)
    private val projectionMatrix = FloatArray(16)
    private val viewProjection = FloatArray(16)
    private val mvp = FloatArray(16)

    override fun onSurfaceCreated(gl: GL10?, config: EGLConfig?) {
        GLES20.glClearColor(0f, 0f, 0f, 1f)

        val textures = IntArray(1)
        GLES20.glGenTextures(1, textures, 0)
        textureId = textures[0]
        GLES20.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, textureId)
        GLES20.glTexParameteri(
            GLES11Ext.GL_TEXTURE_EXTERNAL_OES,
            GLES20.GL_TEXTURE_MIN_FILTER,
            GLES20.GL_LINEAR,
        )
        GLES20.glTexParameteri(
            GLES11Ext.GL_TEXTURE_EXTERNAL_OES,
            GLES20.GL_TEXTURE_MAG_FILTER,
            GLES20.GL_LINEAR,
        )

        backgroundProgram = buildProgram(BACKGROUND_VERTEX, BACKGROUND_FRAGMENT)
        backgroundPosition = GLES20.glGetAttribLocation(backgroundProgram, "aPosition")
        backgroundTexCoord = GLES20.glGetAttribLocation(backgroundProgram, "aTexCoord")

        colorProgram = buildProgram(COLOR_VERTEX, COLOR_FRAGMENT)
        colorPosition = GLES20.glGetAttribLocation(colorProgram, "aPosition")
        colorMvp = GLES20.glGetUniformLocation(colorProgram, "uMvp")
        colorColor = GLES20.glGetUniformLocation(colorProgram, "uColor")

        textProgram = buildProgram(TEXT_VERTEX, TEXT_FRAGMENT)
        textPosition = GLES20.glGetAttribLocation(textProgram, "aPosition")
        textTexCoord = GLES20.glGetAttribLocation(textProgram, "aTexCoord")
        textMvp = GLES20.glGetUniformLocation(textProgram, "uMvp")
        textColor = GLES20.glGetUniformLocation(textProgram, "uColor")
    }

    /** Called from the platform thread when the display rotates. */
    fun onDisplayRotationChanged(rotation: Int) {
        if (rotation == displayRotation) return
        displayRotation = rotation
        viewportChanged = true
    }

    override fun onSurfaceChanged(gl: GL10?, width: Int, height: Int) {
        GLES20.glViewport(0, 0, width, height)
        viewportWidth = max(1, width)
        viewportHeight = max(1, height)
        viewportChanged = true
    }

    override fun onDrawFrame(gl: GL10?) {
        GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT or GLES20.GL_DEPTH_BUFFER_BIT)
        val session = session ?: return

        if (viewportChanged) {
            session.setDisplayGeometry(displayRotation, viewportWidth, viewportHeight)
            viewportChanged = false
        }

        val frame = try {
            session.setCameraTextureName(textureId)
            session.update()
        } catch (e: CameraNotAvailableException) {
            if (!sessionErrorSent) {
                sessionErrorSent = true
                listener.onSessionError()
            }
            return
        } catch (e: Exception) {
            // Routine when pausing races a queued frame; fatal errors repeat
            // and the session's failure path handles them.
            return
        }
        latestFrame = frame
        frameCount++

        drawBackground(frame)

        val camera = frame.camera
        publishTrackingState(camera)
        if (frameCount % PLANE_DIFF_FRAME_STRIDE == 0) diffPlanes(session)

        if (camera.trackingState != TrackingState.TRACKING) return
        cameraPoseMatrix = DoubleArray(16).also { out ->
            val m = FloatArray(16)
            camera.displayOrientedPose.toMatrix(m, 0)
            for (i in 0 until 16) out[i] = m[i].toDouble()
        }

        camera.getViewMatrix(viewMatrix, 0)
        camera.getProjectionMatrix(projectionMatrix, 0, NEAR_CLIP, FAR_CLIP)
        Matrix.multiplyMM(viewProjection, 0, projectionMatrix, 0, viewMatrix, 0)

        drawScene()
    }

    /**
     * Screen-center hit test against the latest frame; call on the GL
     * thread (via `queueEvent`). Returns maps in the wire shape of
     * `MeasureArCodec.decodeHit`.
     */
    fun hitTestCenter(): List<Map<String, Any?>> {
        val frame = latestFrame ?: return emptyList()
        if (frame.camera.trackingState != TrackingState.TRACKING) return emptyList()
        val results = try {
            frame.hitTest(viewportWidth / 2f, viewportHeight / 2f)
        } catch (e: Exception) {
            return emptyList()
        }
        val hits = mutableListOf<Map<String, Any?>>()
        for (hit in results) {
            val trackable = hit.trackable
            val kind: String
            var planeId: String? = null
            var normalUp: Double? = null
            if (trackable is Plane &&
                trackable.type == Plane.Type.HORIZONTAL_UPWARD_FACING &&
                trackable.trackingState == TrackingState.TRACKING
            ) {
                kind = when {
                    trackable.isPoseInPolygon(hit.hitPose) -> "planeGeometry"
                    trackable.isPoseInExtents(hit.hitPose) -> "planeExtent"
                    else -> "planeInfinite"
                }
                planeId = planeIds[trackable]
                normalUp = 1.0
            } else if (trackable is Point &&
                trackable.orientationMode == Point.OrientationMode.ESTIMATED_SURFACE_NORMAL &&
                hit.hitPose.yAxis[1] > MIN_ESTIMATED_NORMAL_UP
            ) {
                // A feature point with a near-vertical estimated normal is
                // the ARCore analogue of ARKit's estimatedHorizontalPlane.
                kind = "estimated"
                normalUp = hit.hitPose.yAxis[1].toDouble()
            } else if (trackable is DepthPoint &&
                hit.hitPose.yAxis[1] > MIN_ESTIMATED_NORMAL_UP
            ) {
                // Depth-map hit on real observed near-horizontal surface -
                // much more accurate than feature points on grass. It has
                // no plane anchor, but it is real observed ground.
                kind = "depth"
                normalUp = hit.hitPose.yAxis[1].toDouble()
            } else {
                continue
            }
            val pose = hit.hitPose
            hits.add(
                mapOf(
                    "kind" to kind,
                    "position" to doubleArrayOf(
                        pose.tx().toDouble(),
                        pose.ty().toDouble(),
                        pose.tz().toDouble(),
                    ),
                    "distance" to hit.distance.toDouble(),
                    "planeId" to planeId,
                    "normalUp" to normalUp,
                ),
            )
        }
        return hits
    }

    /** Replaces the basket's local anchor at [position]. GL thread only. */
    fun setOriginAnchor(position: DoubleArray): DoubleArray? {
        val session = session ?: return null
        val frame = latestFrame ?: return null
        if (frame.camera.trackingState != TrackingState.TRACKING) return null
        originAnchor?.detach()
        originAnchor = session.createAnchor(
            Pose.makeTranslation(
                position[0].toFloat(),
                position[1].toFloat(),
                position[2].toFloat(),
            ),
        )
        return originAnchorPosition()
    }

    /** Current anchor pose after ARCore's latest world-map update. */
    fun originAnchorPosition(): DoubleArray? {
        val anchor = originAnchor ?: return null
        if (anchor.trackingState != TrackingState.TRACKING) return null
        val pose = anchor.pose
        return doubleArrayOf(
            pose.tx().toDouble(),
            pose.ty().toDouble(),
            pose.tz().toDouble(),
        )
    }

    fun clearOriginAnchor() {
        originAnchor?.detach()
        originAnchor = null
    }

    private fun publishTrackingState(camera: Camera) {
        val state = when (camera.trackingState) {
            TrackingState.TRACKING -> "normal"
            TrackingState.PAUSED -> "limited"
            TrackingState.STOPPED -> "notAvailable"
        }
        if (state != lastTrackingState) {
            lastTrackingState = state
            listener.onTrackingChanged(state)
        }
    }

    /**
     * Reports horizontal upward planes to Dart as anchor add/update/remove
     * events. ARCore has no plane callbacks, so this diffs the tracked set
     * every few frames; updates only fire once a plane's center or extent
     * moved meaningfully, keeping channel traffic low.
     */
    private fun diffPlanes(session: Session) {
        val current = HashSet<String>()
        for (plane in session.getAllTrackables(Plane::class.java)) {
            if (plane.type != Plane.Type.HORIZONTAL_UPWARD_FACING) continue
            if (plane.trackingState != TrackingState.TRACKING) continue
            if (plane.subsumedBy != null) continue
            val id = planeIds.getOrPut(plane) { "plane_${nextPlaneId++}" }
            current.add(id)

            val pose = plane.centerPose
            val center = floatArrayOf(pose.tx(), pose.ty(), pose.tz())
            val extent = max(plane.extentX, plane.extentZ)
            val sent = sentPlanes[id]
            if (sent != null &&
                distanceSquared(sent.center, center) < PLANE_CENTER_EPSILON_SQ &&
                kotlin.math.abs(sent.extent - extent) < PLANE_EXTENT_EPSILON
            ) {
                continue
            }
            sentPlanes[id] = SentPlane(center, extent)
            val transform = FloatArray(16)
            pose.toMatrix(transform, 0)
            listener.onPlaneChanged(
                mapOf(
                    "id" to id,
                    "center" to doubleArrayOf(
                        center[0].toDouble(),
                        center[1].toDouble(),
                        center[2].toDouble(),
                    ),
                    "extent" to extent.toDouble(),
                    "transform" to DoubleArray(16) { transform[it].toDouble() },
                ),
            )
        }

        val removed = sentPlanes.keys.filter { it !in current }
        for (id in removed) {
            sentPlanes.remove(id)
            listener.onPlaneRemoved(id)
        }
        if (removed.isNotEmpty()) {
            planeIds.entries.removeAll { it.value in removed }
        }
    }

    private fun distanceSquared(a: FloatArray, b: FloatArray): Float {
        val dx = a[0] - b[0]
        val dy = a[1] - b[1]
        val dz = a[2] - b[2]
        return dx * dx + dy * dy + dz * dz
    }

    private fun drawBackground(frame: Frame) {
        if (frame.hasDisplayGeometryChanged()) {
            frame.transformCoordinates2d(
                Coordinates2d.OPENGL_NORMALIZED_DEVICE_COORDINATES,
                backgroundQuad,
                Coordinates2d.TEXTURE_NORMALIZED,
                backgroundTexCoords,
            )
        }
        if (frame.timestamp == 0L) return

        GLES20.glDisable(GLES20.GL_DEPTH_TEST)
        GLES20.glDepthMask(false)
        GLES20.glDisable(GLES20.GL_BLEND)
        GLES20.glUseProgram(backgroundProgram)
        GLES20.glActiveTexture(GLES20.GL_TEXTURE0)
        GLES20.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, textureId)
        backgroundQuad.position(0)
        backgroundTexCoords.position(0)
        GLES20.glEnableVertexAttribArray(backgroundPosition)
        GLES20.glVertexAttribPointer(
            backgroundPosition, 2, GLES20.GL_FLOAT, false, 0, backgroundQuad,
        )
        GLES20.glEnableVertexAttribArray(backgroundTexCoord)
        GLES20.glVertexAttribPointer(
            backgroundTexCoord, 2, GLES20.GL_FLOAT, false, 0, backgroundTexCoords,
        )
        GLES20.glDrawArrays(GLES20.GL_TRIANGLE_STRIP, 0, 4)
        GLES20.glDisableVertexAttribArray(backgroundPosition)
        GLES20.glDisableVertexAttribArray(backgroundTexCoord)
        GLES20.glDepthMask(true)
    }

    private fun drawScene() {
        scene.render { calls, deadTextures ->
            if (deadTextures.isNotEmpty()) {
                GLES20.glDeleteTextures(deadTextures.size, deadTextures.toIntArray(), 0)
            }
            if (calls.isEmpty()) return@render

            GLES20.glEnable(GLES20.GL_DEPTH_TEST)
            GLES20.glEnable(GLES20.GL_BLEND)
            GLES20.glBlendFunc(GLES20.GL_SRC_ALPHA, GLES20.GL_ONE_MINUS_SRC_ALPHA)
            GLES20.glDisable(GLES20.GL_CULL_FACE)

            for (call in calls) {
                Matrix.multiplyMM(mvp, 0, viewProjection, 0, call.world, 0)
                val mesh = call.mesh
                if (mesh.texCoords != null) {
                    drawTextCall(call)
                } else {
                    GLES20.glUseProgram(colorProgram)
                    GLES20.glUniformMatrix4fv(colorMvp, 1, false, mvp, 0)
                    GLES20.glUniform4fv(colorColor, 1, call.color, 0)
                    mesh.vertices.position(0)
                    mesh.indices.position(0)
                    GLES20.glEnableVertexAttribArray(colorPosition)
                    GLES20.glVertexAttribPointer(
                        colorPosition, 3, GLES20.GL_FLOAT, false, 0, mesh.vertices,
                    )
                    GLES20.glDrawElements(
                        GLES20.GL_TRIANGLES,
                        mesh.indexCount,
                        GLES20.GL_UNSIGNED_SHORT,
                        mesh.indices,
                    )
                    GLES20.glDisableVertexAttribArray(colorPosition)
                }
            }
        }
    }

    private fun drawTextCall(call: MeasureScene.DrawCall) {
        val mesh = call.mesh
        if (call.node.textureId == 0) {
            val bitmap = mesh.bitmap ?: return
            val ids = IntArray(1)
            GLES20.glGenTextures(1, ids, 0)
            GLES20.glBindTexture(GLES20.GL_TEXTURE_2D, ids[0])
            GLES20.glTexParameteri(
                GLES20.GL_TEXTURE_2D,
                GLES20.GL_TEXTURE_MIN_FILTER,
                GLES20.GL_LINEAR,
            )
            GLES20.glTexParameteri(
                GLES20.GL_TEXTURE_2D,
                GLES20.GL_TEXTURE_MAG_FILTER,
                GLES20.GL_LINEAR,
            )
            GLES20.glTexParameteri(
                GLES20.GL_TEXTURE_2D,
                GLES20.GL_TEXTURE_WRAP_S,
                GLES20.GL_CLAMP_TO_EDGE,
            )
            GLES20.glTexParameteri(
                GLES20.GL_TEXTURE_2D,
                GLES20.GL_TEXTURE_WRAP_T,
                GLES20.GL_CLAMP_TO_EDGE,
            )
            GLUtils.texImage2D(GLES20.GL_TEXTURE_2D, 0, bitmap, 0)
            call.node.textureId = ids[0]
        }
        GLES20.glUseProgram(textProgram)
        GLES20.glUniformMatrix4fv(textMvp, 1, false, mvp, 0)
        GLES20.glUniform4fv(textColor, 1, call.color, 0)
        GLES20.glActiveTexture(GLES20.GL_TEXTURE0)
        GLES20.glBindTexture(GLES20.GL_TEXTURE_2D, call.node.textureId)
        mesh.vertices.position(0)
        mesh.texCoords!!.position(0)
        mesh.indices.position(0)
        GLES20.glEnableVertexAttribArray(textPosition)
        GLES20.glVertexAttribPointer(
            textPosition, 3, GLES20.GL_FLOAT, false, 0, mesh.vertices,
        )
        GLES20.glEnableVertexAttribArray(textTexCoord)
        GLES20.glVertexAttribPointer(
            textTexCoord, 2, GLES20.GL_FLOAT, false, 0, mesh.texCoords,
        )
        GLES20.glDrawElements(
            GLES20.GL_TRIANGLES,
            mesh.indexCount,
            GLES20.GL_UNSIGNED_SHORT,
            mesh.indices,
        )
        GLES20.glDisableVertexAttribArray(textPosition)
        GLES20.glDisableVertexAttribArray(textTexCoord)
    }

    companion object {
        private const val NEAR_CLIP = 0.05f
        private const val FAR_CLIP = 100f
        private const val PLANE_DIFF_FRAME_STRIDE = 5
        private const val PLANE_CENTER_EPSILON_SQ = 0.01f * 0.01f
        private const val PLANE_EXTENT_EPSILON = 0.05f
        /**
         * Loosest surface normal a depth or feature-point hit may have and
         * still count as ground: cos(75 degrees).
         *
         * This gate exists only to reject walls, trunks and the basket pole
         * - not to judge ground quality. Per-point normal estimates over
         * vegetation are extremely noisy, so a tight gate here silently
         * discards exactly the readings that reach real ground, while plane
         * hits (assigned a normal of 1.0 outright) bypass the check entirely
         * and win by default. The Dart side owns the real filtering: the
         * observation grid's slope-consistency rule, and the much stricter
         * 0.9 normal required for origin placement.
         */
        private const val MIN_ESTIMATED_NORMAL_UP = 0.25881904f

        private fun direct(data: FloatArray): FloatBuffer =
            ByteBuffer.allocateDirect(data.size * 4)
                .order(ByteOrder.nativeOrder())
                .asFloatBuffer()
                .put(data)
                .also { it.position(0) }

        private fun buildProgram(vertexSource: String, fragmentSource: String): Int {
            val vertex = compileShader(GLES20.GL_VERTEX_SHADER, vertexSource)
            val fragment = compileShader(GLES20.GL_FRAGMENT_SHADER, fragmentSource)
            val program = GLES20.glCreateProgram()
            GLES20.glAttachShader(program, vertex)
            GLES20.glAttachShader(program, fragment)
            GLES20.glLinkProgram(program)
            GLES20.glDeleteShader(vertex)
            GLES20.glDeleteShader(fragment)
            return program
        }

        private fun compileShader(type: Int, source: String): Int {
            val shader = GLES20.glCreateShader(type)
            GLES20.glShaderSource(shader, source)
            GLES20.glCompileShader(shader)
            return shader
        }

        private const val BACKGROUND_VERTEX = """
            attribute vec2 aPosition;
            attribute vec2 aTexCoord;
            varying vec2 vTexCoord;
            void main() {
              gl_Position = vec4(aPosition, 0.0, 1.0);
              vTexCoord = aTexCoord;
            }
        """

        private const val BACKGROUND_FRAGMENT = """
            #extension GL_OES_EGL_image_external : require
            precision mediump float;
            varying vec2 vTexCoord;
            uniform samplerExternalOES uTexture;
            void main() {
              gl_FragColor = texture2D(uTexture, vTexCoord);
            }
        """

        private const val COLOR_VERTEX = """
            attribute vec4 aPosition;
            uniform mat4 uMvp;
            void main() {
              gl_Position = uMvp * aPosition;
            }
        """

        private const val COLOR_FRAGMENT = """
            precision mediump float;
            uniform vec4 uColor;
            void main() {
              gl_FragColor = uColor;
            }
        """

        private const val TEXT_VERTEX = """
            attribute vec4 aPosition;
            attribute vec2 aTexCoord;
            uniform mat4 uMvp;
            varying vec2 vTexCoord;
            void main() {
              gl_Position = uMvp * aPosition;
              vTexCoord = aTexCoord;
            }
        """

        private const val TEXT_FRAGMENT = """
            precision mediump float;
            varying vec2 vTexCoord;
            uniform vec4 uColor;
            uniform sampler2D uTexture;
            void main() {
              float a = uColor.a * texture2D(uTexture, vTexCoord).a;
              // The label's mesh is a full rectangular quad, but only the
              // glyph pixels inside it should be visible or occlude other
              // geometry - otherwise the quad's transparent margin writes
              // to the depth buffer and hides whatever is drawn behind it
              // (e.g. a ring line passing under a label).
              if (a < 0.01) discard;
              gl_FragColor = vec4(uColor.rgb, a);
            }
        """
    }
}
