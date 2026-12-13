package com.erlendjohnsen.dgputt.measure

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.opengl.Matrix
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.FloatBuffer
import java.nio.ShortBuffer
import kotlin.math.ceil
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.sin

/**
 * The Measure AR view's scene graph: a flat, thread-safe store of named
 * nodes with parent links, matching the node semantics the Dart driver
 * relies on from SceneKit - local transforms compose down the parent
 * chain, `hidden` hides a subtree, removing a node removes its subtree.
 *
 * Geometry conventions mirror SceneKit's primitives (see
 * `measure_ar_types.dart`): boxes centered with width/height/length along
 * X/Y/Z, cylinders and tubes centered with their axis along Y, text in the
 * XY plane anchored at the baseline's bottom-left with ~36-unit glyphs.
 *
 * Nodes are mutated from the platform thread and drawn from the GL thread;
 * all access goes through [withNodes] / the mutators, synchronized on the
 * store.
 */
class MeasureScene {
    class Node(
        val name: String,
        val parent: String?,
        val mesh: Mesh?,
        @Volatile var hidden: Boolean,
    ) {
        /** Column-major local transform; guarded by the scene lock. */
        val localTransform = FloatArray(16).also { Matrix.setIdentityM(it, 0) }

        /** Premultiplied RGBA in 0..1; guarded by the scene lock. */
        val color = FloatArray(4)

        /** GL texture for text meshes, created lazily on the GL thread. */
        var textureId = 0
    }

    /**
     * Triangle mesh. [texCoords] and [bitmap] are set for text quads only;
     * the bitmap is uploaded to [Node.textureId] on first draw.
     */
    class Mesh(
        val vertices: FloatBuffer,
        val indices: ShortBuffer,
        val indexCount: Int,
        val texCoords: FloatBuffer? = null,
        val bitmap: Bitmap? = null,
    )

    private val nodes = LinkedHashMap<String, Node>()

    /** Texture ids orphaned by node removal, drained on the GL thread. */
    private val orphanedTextures = mutableListOf<Int>()

    fun addNode(
        name: String,
        parent: String?,
        mesh: Mesh?,
        colorArgb: Long,
        alpha: Double,
        position: DoubleArray?,
        transform: DoubleArray?,
        hidden: Boolean,
    ) = synchronized(this) {
        val node = Node(name, parent, mesh, hidden)
        setColor(node, colorArgb, alpha)
        if (transform != null) {
            for (i in 0 until 16) node.localTransform[i] = transform[i].toFloat()
        } else if (position != null) {
            node.localTransform[12] = position[0].toFloat()
            node.localTransform[13] = position[1].toFloat()
            node.localTransform[14] = position[2].toFloat()
        }
        nodes[name] = node
    }

    fun setPosition(name: String, position: DoubleArray) = synchronized(this) {
        val node = nodes[name] ?: return
        node.localTransform[12] = position[0].toFloat()
        node.localTransform[13] = position[1].toFloat()
        node.localTransform[14] = position[2].toFloat()
    }

    fun setTransform(name: String, transform: DoubleArray) = synchronized(this) {
        val node = nodes[name] ?: return
        for (i in 0 until 16) node.localTransform[i] = transform[i].toFloat()
    }

    fun setHidden(name: String, hidden: Boolean) = synchronized(this) {
        nodes[name]?.hidden = hidden
    }

    fun setMaterial(name: String, colorArgb: Long, alpha: Double) = synchronized(this) {
        val node = nodes[name] ?: return
        setColor(node, colorArgb, alpha)
    }

    fun removeNode(name: String) = synchronized(this) {
        if (!nodes.containsKey(name)) return
        val removed = hashSetOf(name)
        var grew = true
        while (grew) {
            grew = false
            for (node in nodes.values) {
                if (node.parent in removed && removed.add(node.name)) grew = true
            }
        }
        for (dead in removed) {
            val node = nodes.remove(dead) ?: continue
            if (node.textureId != 0) orphanedTextures.add(node.textureId)
        }
    }

    /**
     * Runs [draw] on the GL thread with a consistent snapshot of the scene:
     * per visible mesh node, its world transform, mesh, color and node (for
     * lazy texture upload). Also returns textures to delete.
     */
    fun render(draw: (List<DrawCall>, List<Int>) -> Unit) {
        val calls: List<DrawCall>
        val deadTextures: List<Int>
        synchronized(this) {
            val worlds = HashMap<String, FloatArray?>()
            val hiddens = HashMap<String, Boolean>()
            calls = nodes.values.mapNotNull { node ->
                val mesh = node.mesh ?: return@mapNotNull null
                if (effectiveHidden(node, hiddens)) return@mapNotNull null
                val world = worldTransform(node, worlds) ?: return@mapNotNull null
                DrawCall(node, mesh, world.copyOf(), node.color.copyOf())
            }
            deadTextures = orphanedTextures.toList()
            orphanedTextures.clear()
        }
        draw(calls, deadTextures)
    }

    class DrawCall(
        val node: Node,
        val mesh: Mesh,
        val world: FloatArray,
        val color: FloatArray,
    )

    private fun setColor(node: Node, colorArgb: Long, alpha: Double) {
        val a = ((colorArgb ushr 24) and 0xFF) / 255f * alpha.toFloat()
        node.color[0] = ((colorArgb ushr 16) and 0xFF) / 255f
        node.color[1] = ((colorArgb ushr 8) and 0xFF) / 255f
        node.color[2] = (colorArgb and 0xFF) / 255f
        node.color[3] = a
    }

    private fun effectiveHidden(node: Node, cache: HashMap<String, Boolean>): Boolean {
        cache[node.name]?.let { return it }
        val hidden = node.hidden ||
            (node.parent != null && nodes[node.parent]?.let { effectiveHidden(it, cache) } ?: false)
        cache[node.name] = hidden
        return hidden
    }

    private fun worldTransform(
        node: Node,
        cache: HashMap<String, FloatArray?>,
    ): FloatArray? {
        cache[node.name]?.let { return it }
        if (node.name in cache) return null
        val world: FloatArray? = if (node.parent == null) {
            node.localTransform
        } else {
            val parent = nodes[node.parent]?.let { worldTransform(it, cache) }
            if (parent == null) {
                null
            } else {
                FloatArray(16).also { Matrix.multiplyMM(it, 0, parent, 0, node.localTransform, 0) }
            }
        }
        cache[node.name] = world
        return world
    }

    companion object {
        private const val CIRCLE_SEGMENTS = 48

        /**
         * Glyph size in local units. iOS builds its label geometry from
         * SCNText's tight glyph outlines (~36 units), whereas here the quad
         * is sized from Roboto's full font metrics (ascent→descent line
         * box), which renders visibly taller per unit. This is tuned well
         * below 36 so the on-device label matches iOS; retune here if the
         * Android labels still look off relative to iPhone.
         */
        private const val TEXT_UNIT_SIZE = 14f

        /** Bitmap resolution: pixels per local text unit. */
        private const val TEXT_PIXELS_PER_UNIT = 4f

        fun buildMesh(geometry: Map<*, *>): Mesh = when (geometry["type"] as String) {
            "box" -> box(
                (geometry["width"] as Number).toFloat(),
                (geometry["height"] as Number).toFloat(),
                (geometry["length"] as Number).toFloat(),
            )
            "cylinder" -> cylinder(
                (geometry["radius"] as Number).toFloat(),
                (geometry["height"] as Number).toFloat(),
            )
            "tube" -> tube(
                (geometry["innerRadius"] as Number).toFloat(),
                (geometry["outerRadius"] as Number).toFloat(),
                (geometry["height"] as Number).toFloat(),
            )
            "text" -> text(geometry["text"] as String)
            else -> throw IllegalArgumentException("Unknown geometry: ${geometry["type"]}")
        }

        private fun floatBuffer(data: FloatArray): FloatBuffer =
            ByteBuffer.allocateDirect(data.size * 4)
                .order(ByteOrder.nativeOrder())
                .asFloatBuffer()
                .put(data)
                .also { it.position(0) }

        private fun shortBuffer(data: ShortArray): ShortBuffer =
            ByteBuffer.allocateDirect(data.size * 2)
                .order(ByteOrder.nativeOrder())
                .asShortBuffer()
                .put(data)
                .also { it.position(0) }

        private fun box(width: Float, height: Float, length: Float): Mesh {
            val hw = width / 2f
            val hh = height / 2f
            val hl = length / 2f
            val vertices = floatArrayOf(
                -hw, -hh, -hl, hw, -hh, -hl, hw, hh, -hl, -hw, hh, -hl,
                -hw, -hh, hl, hw, -hh, hl, hw, hh, hl, -hw, hh, hl,
            )
            val indices = shortArrayOf(
                0, 1, 2, 0, 2, 3, // back
                4, 6, 5, 4, 7, 6, // front
                0, 3, 7, 0, 7, 4, // left
                1, 5, 6, 1, 6, 2, // right
                3, 2, 6, 3, 6, 7, // top
                0, 4, 5, 0, 5, 1, // bottom
            )
            return Mesh(floatBuffer(vertices), shortBuffer(indices), indices.size)
        }

        private fun cylinder(radius: Float, height: Float): Mesh {
            val n = CIRCLE_SEGMENTS
            val hh = height / 2f
            // 2n rim vertices (top + bottom) followed by 2 cap centers.
            val vertices = FloatArray((2 * n + 2) * 3)
            for (i in 0 until n) {
                val a = 2.0 * Math.PI * i / n
                val x = (radius * cos(a)).toFloat()
                val z = (radius * sin(a)).toFloat()
                vertices[i * 3] = x
                vertices[i * 3 + 1] = hh
                vertices[i * 3 + 2] = z
                vertices[(n + i) * 3] = x
                vertices[(n + i) * 3 + 1] = -hh
                vertices[(n + i) * 3 + 2] = z
            }
            val topCenter = 2 * n
            val bottomCenter = 2 * n + 1
            vertices[topCenter * 3 + 1] = hh
            vertices[bottomCenter * 3 + 1] = -hh
            val indices = ShortArray(n * 12)
            var k = 0
            for (i in 0 until n) {
                val j = (i + 1) % n
                // Side quad.
                indices[k++] = i.toShort()
                indices[k++] = (n + i).toShort()
                indices[k++] = (n + j).toShort()
                indices[k++] = i.toShort()
                indices[k++] = (n + j).toShort()
                indices[k++] = j.toShort()
                // Caps.
                indices[k++] = topCenter.toShort()
                indices[k++] = i.toShort()
                indices[k++] = j.toShort()
                indices[k++] = bottomCenter.toShort()
                indices[k++] = (n + j).toShort()
                indices[k++] = (n + i).toShort()
            }
            return Mesh(floatBuffer(vertices), shortBuffer(indices), indices.size)
        }

        private fun tube(innerRadius: Float, outerRadius: Float, height: Float): Mesh {
            val n = CIRCLE_SEGMENTS
            val hh = height / 2f
            // Rings: top-outer, top-inner, bottom-outer, bottom-inner.
            val vertices = FloatArray(4 * n * 3)
            for (i in 0 until n) {
                val a = 2.0 * Math.PI * i / n
                val c = cos(a).toFloat()
                val s = sin(a).toFloat()
                for ((ring, radiusY) in listOf(
                    0 to (outerRadius to hh),
                    1 to (innerRadius to hh),
                    2 to (outerRadius to -hh),
                    3 to (innerRadius to -hh),
                )) {
                    val (r, y) = radiusY
                    val base = (ring * n + i) * 3
                    vertices[base] = r * c
                    vertices[base + 1] = y
                    vertices[base + 2] = r * s
                }
            }
            val indices = ShortArray(n * 24)
            var k = 0
            fun quad(a: Int, b: Int, c: Int, d: Int) {
                indices[k++] = a.toShort()
                indices[k++] = b.toShort()
                indices[k++] = c.toShort()
                indices[k++] = a.toShort()
                indices[k++] = c.toShort()
                indices[k++] = d.toShort()
            }
            for (i in 0 until n) {
                val j = (i + 1) % n
                quad(i, j, n + j, n + i) // top annulus
                quad(2 * n + i, 3 * n + i, 3 * n + j, 2 * n + j) // bottom annulus
                quad(i, 2 * n + i, 2 * n + j, j) // outer wall
                quad(n + i, n + j, 3 * n + j, 3 * n + i) // inner wall
            }
            return Mesh(floatBuffer(vertices), shortBuffer(indices), indices.size)
        }

        /**
         * White text on transparent, rendered to a bitmap and mapped onto a
         * quad in the XY plane whose local units mimic SCNText: ~36-unit
         * glyphs, baseline at y = 0, anchored at the text's left edge. The
         * draw call tints it with the node color.
         */
        private fun text(text: String): Mesh {
            val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                textSize = TEXT_UNIT_SIZE * TEXT_PIXELS_PER_UNIT
                color = Color.WHITE
            }
            val metrics = paint.fontMetrics
            val widthPx = max(1, ceil(paint.measureText(text).toDouble()).toInt())
            val heightPx = max(1, ceil((metrics.descent - metrics.ascent).toDouble()).toInt())
            val bitmap = Bitmap.createBitmap(widthPx, heightPx, Bitmap.Config.ARGB_8888)
            Canvas(bitmap).drawText(text, 0f, -metrics.ascent, paint)

            val widthUnits = widthPx / TEXT_PIXELS_PER_UNIT
            val topUnits = -metrics.ascent / TEXT_PIXELS_PER_UNIT
            val bottomUnits = -metrics.descent / TEXT_PIXELS_PER_UNIT
            val vertices = floatArrayOf(
                0f, bottomUnits, 0f,
                widthUnits, bottomUnits, 0f,
                widthUnits, topUnits, 0f,
                0f, topUnits, 0f,
            )
            // Bitmap row 0 is the glyph top.
            val texCoords = floatArrayOf(0f, 1f, 1f, 1f, 1f, 0f, 0f, 0f)
            val indices = shortArrayOf(0, 1, 2, 0, 2, 3)
            return Mesh(
                floatBuffer(vertices),
                shortBuffer(indices),
                indices.size,
                floatBuffer(texCoords),
                bitmap,
            )
        }
    }
}
