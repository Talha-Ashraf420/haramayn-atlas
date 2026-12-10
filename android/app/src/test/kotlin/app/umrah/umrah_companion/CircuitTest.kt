package app.umrah.umrah_companion

import kotlin.math.*
import org.junit.Assert.*
import org.junit.Test

class CircuitTest {
    private val tracker = Circuit(0.0, 0.0)
    private fun sample(degrees: Int, second: Int, accuracy: Double = 2.0): Circuit.Event {
        val theta = Math.toRadians(degrees.toDouble())
        return tracker.update(50 * sin(theta) / 111320, 50 * cos(theta) / 111320, accuracy, second.toDouble())
    }
    @Test fun sevenCounterclockwiseLoopsProduceSevenCrossings() {
        val crossings = (0..2520).filter { sample(it,it) == Circuit.Event.LAP }
        assertEquals((1..7).map { it * 360 },crossings)
    }
    @Test fun driftingAcrossStartDoesNotAddALap() {
        for(i in 0..200) assertNotEquals(Circuit.Event.LAP,sample(if(i%2==0) 2 else -2,i))
    }
    @Test fun reverseDoesNotEarnProgress() {
        for(i in 0..390) assertNotEquals(Circuit.Event.LAP,sample(-i,i))
    }
    @Test fun gapRequiresUserToMarkTheLineAgain() {
        sample(0,0)
        assertEquals(Circuit.Event.INTERRUPTED,sample(1,25))
        assertEquals(Circuit.Event.INTERRUPTED,sample(2,26))
    }
    @Test fun poorFixCannotArmOrAdvanceCounter() {
        assertEquals(Circuit.Event.WEAK,sample(0,0,30.0))
        assertEquals(Circuit.Event.READY,sample(90,5))
        assertEquals(Circuit.Event.WEAK,sample(200,6,25.0))
    }
    @Test fun guidedCueNeedsTwoPreciseFixesBeyondItsUncertainty() {
        val gate = TawafCueGate()
        assertFalse(gate.crossed(273.0, 270.0, 50.0, 5.0))
        assertFalse(gate.crossed(280.0, 270.0, 50.0, 5.0))
        assertFalse(gate.crossed(282.0, 270.0, 50.0, 10.0))
        assertFalse(gate.crossed(283.0, 270.0, 50.0, 5.0))
        assertTrue(gate.crossed(284.0, 270.0, 50.0, 5.0))
        gate.reset()
        assertFalse(gate.crossed(359.0, 360.0, 50.0, 5.0))
        assertFalse(gate.crossed(368.0, 360.0, 50.0, 5.0))
        assertTrue(gate.crossed(369.0, 360.0, 50.0, 5.0))
    }

}
