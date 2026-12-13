package com.erlendjohnsen.dgputt.wear.data

import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.io.ObjectInputStream
import java.io.ObjectOutputStream
import java.io.Serializable

/**
 * Java-serialization helpers matching the phone-side `watch_connectivity`
 * plugin, which exchanges payloads as Java-serialized objects (NOT Wear
 * `DataMap`). Only core JDK collection/wrapper types are used, so bytes written
 * here deserialize cleanly in the phone app and vice versa.
 */
object Serialization {
    fun toBytes(obj: Serializable): ByteArray =
        ByteArrayOutputStream().use { baos ->
            ObjectOutputStream(baos).use { it.writeObject(obj) }
            baos.toByteArray()
        }

    fun fromBytes(bytes: ByteArray): Any? =
        ObjectInputStream(ByteArrayInputStream(bytes)).use { it.readObject() }

    @Suppress("UNCHECKED_CAST")
    fun mapFromBytes(bytes: ByteArray): Map<String, Any?> =
        (fromBytes(bytes) as? Map<String, Any?>) ?: emptyMap()
}

// --- Safe readers for maps deserialized from the phone -----------------------
// Phone-encoded numbers arrive as Integer or Long depending on magnitude, so
// coerce through Number rather than casting directly.

fun Map<String, Any?>.string(key: String): String? = this[key] as? String

fun Map<String, Any?>.int(key: String): Int? = (this[key] as? Number)?.toInt()

/** Use for 64-bit values (e.g. timestamps) - int() would truncate them. */
fun Map<String, Any?>.long(key: String): Long? = (this[key] as? Number)?.toLong()

fun Map<String, Any?>.double(key: String): Double? = (this[key] as? Number)?.toDouble()

fun Map<String, Any?>.bool(key: String): Boolean? = this[key] as? Boolean

fun Map<String, Any?>.stringList(key: String): List<String> =
    (this[key] as? List<*>)?.filterIsInstance<String>() ?: emptyList()

fun Map<String, Any?>.intList(key: String): List<Int> =
    (this[key] as? List<*>)?.mapNotNull { (it as? Number)?.toInt() } ?: emptyList()

@Suppress("UNCHECKED_CAST")
fun Map<String, Any?>.map(key: String): Map<String, Any?>? =
    this[key] as? Map<String, Any?>

@Suppress("UNCHECKED_CAST")
fun Map<String, Any?>.mapList(key: String): List<Map<String, Any?>> =
    (this[key] as? List<*>)?.filterIsInstance<Map<String, Any?>>() ?: emptyList()
