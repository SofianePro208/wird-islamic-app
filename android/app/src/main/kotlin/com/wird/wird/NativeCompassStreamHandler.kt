package com.wird.wird

import android.content.Context
import android.hardware.GeomagneticField
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.Surface
import io.flutter.plugin.common.EventChannel
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.sin
import kotlin.math.sqrt

/**
 * Native Android compass backed directly by [SensorManager] and
 * [GeomagneticField] (replaces third-party `true_compass` plugin).
 *
 * - Prefers [Sensor.TYPE_ROTATION_VECTOR] and falls back automatically to
 *   [Sensor.TYPE_ACCELEROMETER] + [Sensor.TYPE_MAGNETIC_FIELD].
 * - Applies circular `(cos, sin)` low-pass filtering in Kotlin so heading
 *   transitions across `359° <-> 0°` never spin around `180°`.
 * - Supplies live True North declination, expected Earth field (µT), raw
 *   magnetometer intensity (µT), and calibration accuracy status.
 */
class NativeCompassStreamHandler(
    private val context: Context,
    private val displayRotationProvider: () -> Int = { Surface.ROTATION_0 },
) : EventChannel.StreamHandler, SensorEventListener {

    private val sensorManager: SensorManager? =
        context.getSystemService(Context.SENSOR_SERVICE) as? SensorManager
    private val mainHandler = Handler(Looper.getMainLooper())

    private var eventSink: EventChannel.EventSink? = null
    private var activeSensorMode: String = "none"

    private var rotationVectorSensor: Sensor? = null
    private var accelerometerSensor: Sensor? = null
    private var magnetometerSensor: Sensor? = null

    private var latitude: Double = 36.7538
    private var longitude: Double = 3.0588
    private var cachedDeclinationDeg: Double = 0.0
    private var cachedExpectedFieldUt: Double = 45.0

    private val rotationMatrix = FloatArray(9)
    private val remappedMatrix = FloatArray(9)
    private val orientationAngles = FloatArray(3)
    private val accelValues = FloatArray(3)
    private val magValues = FloatArray(3)
    private var hasAccel = false
    private var hasMag = false

    private var rawFieldStrengthUt: Double? = null
    private var latestAccuracy: Int = SensorManager.SENSOR_STATUS_ACCURACY_MEDIUM
    private var smoothedCos: Double? = null
    private var smoothedSin: Double? = null
    private var lastEmitElapsedMs: Long = 0L

    private val lowPassAlpha = 0.25
    private val minEmitIntervalMs = 45L

    init {
        recomputeGeomagneticField()
    }

    fun checkAvailability(): Map<String, Any?> {
        val sm = sensorManager ?: return mapOf(
            "status" to "unsupported",
            "sensorType" to "none",
        )
        val rot = sm.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
        if (rot != null) {
            return mapOf(
                "status" to "available",
                "sensorType" to "rotation_vector",
            )
        }
        val accel = sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        val mag = sm.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)
        if (accel != null && mag != null) {
            return mapOf(
                "status" to "available",
                "sensorType" to "accel_mag",
            )
        }
        return mapOf(
            "status" to "no_sensor",
            "sensorType" to "none",
        )
    }

    fun setLocation(lat: Double, lng: Double) {
        latitude = lat.coerceIn(-89.9999, 89.9999)
        longitude = lng.coerceIn(-180.0, 180.0)
        recomputeGeomagneticField()
    }

    fun getGeomagneticInfo(lat: Double, lng: Double): Map<String, Double> {
        val safeLat = lat.coerceIn(-89.9999, 89.9999).toFloat()
        val safeLng = lng.coerceIn(-180.0, 180.0).toFloat()
        val field = GeomagneticField(safeLat, safeLng, 0f, System.currentTimeMillis())
        return mapOf(
            "declinationDegrees" to field.declination.toDouble(),
            "expectedFieldUt" to (field.fieldStrength.toDouble() / 1000.0),
        )
    }

    private fun recomputeGeomagneticField() {
        try {
            val field = GeomagneticField(
                latitude.toFloat(),
                longitude.toFloat(),
                0f,
                System.currentTimeMillis(),
            )
            cachedDeclinationDeg = field.declination.toDouble()
            cachedExpectedFieldUt = field.fieldStrength.toDouble() / 1000.0
        } catch (_: Exception) {
            cachedDeclinationDeg = 0.0
            cachedExpectedFieldUt = 45.0
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        stopSensors()
        eventSink = events
        resetFilters()

        val sm = sensorManager
        if (sm == null) {
            events?.error("unsupported", "SensorManager is unavailable", null)
            return
        }

        val rot = sm.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
        val mag = sm.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)
        magnetometerSensor = mag

        if (rot != null) {
            rotationVectorSensor = rot
            activeSensorMode = "rotation_vector"
            sm.registerListener(this, rot, SensorManager.SENSOR_DELAY_UI)
            if (mag != null) {
                sm.registerListener(this, mag, SensorManager.SENSOR_DELAY_NORMAL)
            }
            return
        }

        val accel = sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        if (accel != null && mag != null) {
            accelerometerSensor = accel
            activeSensorMode = "accel_mag"
            sm.registerListener(this, accel, SensorManager.SENSOR_DELAY_UI)
            sm.registerListener(this, mag, SensorManager.SENSOR_DELAY_UI)
            return
        }

        activeSensorMode = "none"
        events?.error("no_sensor", "No orientation or magnetometer sensor found", null)
    }

    override fun onCancel(arguments: Any?) {
        stopSensors()
        eventSink = null
    }

    fun release() {
        stopSensors()
        eventSink = null
        mainHandler.removeCallbacksAndMessages(null)
    }

    private fun stopSensors() {
        try {
            sensorManager?.unregisterListener(this)
        } catch (_: Exception) {
            // Safe cleanup.
        }
        rotationVectorSensor = null
        accelerometerSensor = null
        magnetometerSensor = null
        hasAccel = false
        hasMag = false
        activeSensorMode = "none"
    }

    private fun resetFilters() {
        smoothedCos = null
        smoothedSin = null
        rawFieldStrengthUt = null
        hasAccel = false
        hasMag = false
        lastEmitElapsedMs = 0L
    }

    override fun onSensorChanged(event: SensorEvent?) {
        if (event == null || eventSink == null) return

        when (event.sensor.type) {
            Sensor.TYPE_MAGNETIC_FIELD -> {
                val x = event.values[0]
                val y = event.values[1]
                val z = event.values[2]
                val magnitude = sqrt((x * x + y * y + z * z).toDouble())
                if (magnitude.isFinite() && magnitude >= 0.0) {
                    rawFieldStrengthUt = magnitude
                }
                if (activeSensorMode == "accel_mag") {
                    System.arraycopy(event.values, 0, magValues, 0, 3)
                    hasMag = true
                    emitFromAccelMagIfReady()
                }
            }

            Sensor.TYPE_ACCELEROMETER -> {
                if (activeSensorMode == "accel_mag") {
                    System.arraycopy(event.values, 0, accelValues, 0, 3)
                    hasAccel = true
                    emitFromAccelMagIfReady()
                }
            }

            Sensor.TYPE_ROTATION_VECTOR -> {
                SensorManager.getRotationMatrixFromVector(rotationMatrix, event.values)
                emitAzimuthFromMatrix(rotationMatrix)
            }
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {
        if (sensor == null) return
        if (sensor.type == Sensor.TYPE_MAGNETIC_FIELD ||
            sensor.type == Sensor.TYPE_ROTATION_VECTOR
        ) {
            latestAccuracy = accuracy
        }
    }

    private fun emitFromAccelMagIfReady() {
        if (!hasAccel || !hasMag) return
        val ok = SensorManager.getRotationMatrix(rotationMatrix, null, accelValues, magValues)
        if (!ok) return
        emitAzimuthFromMatrix(rotationMatrix)
    }

    private fun emitAzimuthFromMatrix(rawMatrix: FloatArray) {
        val nowMs = SystemClock.elapsedRealtime()
        if (nowMs - lastEmitElapsedMs < minEmitIntervalMs) return

        val matrix = remapForDisplayRotation(rawMatrix)
        SensorManager.getOrientation(matrix, orientationAngles)
        val azimuthDeg = normalize360(Math.toDegrees(orientationAngles[0].toDouble()))
        if (!azimuthDeg.isFinite()) return

        val smoothedMag = smoothCircular(azimuthDeg) ?: return
        val trueHeading = normalize360(smoothedMag + cachedDeclinationDeg)
        lastEmitElapsedMs = nowMs

        val payload = hashMapOf<String, Any?>(
            "magneticHeading" to smoothedMag,
            "trueHeading" to trueHeading,
            "declination" to cachedDeclinationDeg,
            "expectedFieldUt" to cachedExpectedFieldUt,
            "fieldStrengthUt" to rawFieldStrengthUt,
            "accuracy" to mapAccuracy(latestAccuracy),
            "sensorType" to activeSensorMode,
        )
        mainHandler.post {
            eventSink?.success(payload)
        }
    }

    private fun remapForDisplayRotation(source: FloatArray): FloatArray {
        val rotation = try {
            displayRotationProvider()
        } catch (_: Exception) {
            Surface.ROTATION_0
        }

        val (axisX, axisY) = when (rotation) {
            Surface.ROTATION_90 -> SensorManager.AXIS_Y to SensorManager.AXIS_MINUS_X
            Surface.ROTATION_180 -> SensorManager.AXIS_MINUS_X to SensorManager.AXIS_MINUS_Y
            Surface.ROTATION_270 -> SensorManager.AXIS_MINUS_Y to SensorManager.AXIS_X
            else -> return source
        }
        val ok = SensorManager.remapCoordinateSystem(source, axisX, axisY, remappedMatrix)
        return if (ok) remappedMatrix else source
    }

    private fun smoothCircular(rawDeg: Double): Double? {
        val rad = Math.toRadians(rawDeg)
        val sampleCos = cos(rad)
        val sampleSin = sin(rad)
        val prevCos = smoothedCos
        val prevSin = smoothedSin
        if (prevCos == null || prevSin == null) {
            smoothedCos = sampleCos
            smoothedSin = sampleSin
            return rawDeg
        }
        val nextCos = prevCos + lowPassAlpha * (sampleCos - prevCos)
        val nextSin = prevSin + lowPassAlpha * (sampleSin - prevSin)
        val mag = sqrt(nextCos * nextCos + nextSin * nextSin)
        if (mag < 1e-6) {
            smoothedCos = sampleCos
            smoothedSin = sampleSin
        } else {
            smoothedCos = nextCos / mag
            smoothedSin = nextSin / mag
        }
        return normalize360(Math.toDegrees(atan2(smoothedSin!!, smoothedCos!!)))
    }

    private fun normalize360(degrees: Double): Double {
        val wrapped = degrees % 360.0
        return when {
            wrapped == 0.0 -> 0.0
            wrapped < 0.0 -> wrapped + 360.0
            else -> wrapped
        }
    }

    private fun mapAccuracy(accuracy: Int): String = when (accuracy) {
        SensorManager.SENSOR_STATUS_ACCURACY_HIGH -> "high"
        SensorManager.SENSOR_STATUS_ACCURACY_MEDIUM -> "medium"
        SensorManager.SENSOR_STATUS_ACCURACY_LOW -> "low"
        SensorManager.SENSOR_STATUS_UNRELIABLE -> "unreliable"
        else -> "unknown"
    }
}
