package app.umrah.umrah_companion

import kotlin.math.*

/** Signed angular travel around a fixed center. Screen orientation never enters the calculation. */
class Circuit(private val centerLat: Double, private val centerLon: Double) {
    private var previous: Double? = null
    private var last = 0L
    private var travel = 0.0
    private var lastRadius = 0.0
    var interrupted = false
        private set
    enum class Event { WEAK, READY, MOVING, LAP, INTERRUPTED }

    fun update(lat: Double, lon: Double, accuracy: Double, seconds: Double): Event {
        if (interrupted) return Event.INTERRUPTED
        val now = (seconds * 1000).toLong()
        val before = previous
        if (before != null && now - last > 20000) return interrupt()
        val north = (lat - centerLat) * 111320
        val east = (lon - centerLon) * 111320 * cos(Math.toRadians(centerLat))
        val radius = hypot(east, north)
        if (accuracy <= 0 || accuracy > min(18.0, radius * 0.35) || radius !in 8.0..600.0) return Event.WEAK
        val angle = Math.toDegrees(atan2(north, east))
        if (before == null) {
            previous = angle
            last = now
            lastRadius = radius
            return Event.READY
        }
        if (now <= last) return Event.WEAK
        val delta = (angle - before + 540) % 360 - 180
        val jump = hypot(Math.toRadians(delta) * radius, radius - lastRadius)
        if (abs(delta) > 70 || jump > 4 * (now - last) / 1000.0 + 2 * accuracy + 4) return interrupt()
        travel += delta
        last = now
        lastRadius = radius
        previous = angle
        if (travel >= 360 - 1e-7) {
            travel -= 360
            return Event.LAP
        }
        return Event.MOVING
    }

    private fun interrupt(): Event {
        interrupted = true
        return Event.INTERRUPTED
    }
}
