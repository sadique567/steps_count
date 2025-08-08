package com.example.fitness_tracking_app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.os.IBinder
import android.util.Log
import androidx.core.app.NotificationCompat
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import android.content.SharedPreferences

class StepCounterService : Service(), SensorEventListener {
    private val TAG = "StepCounterService"
    private val NOTIFICATION_CHANNEL_ID = "step_counter_channel"
    private val NOTIFICATION_ID = 1
    private lateinit var sensorManager: SensorManager
    private var stepSensor: Sensor? = null
    private var lastStepCount: Int = -1
    private lateinit var sharedPreferences: SharedPreferences

    override fun onCreate() {
        super.onCreate()
        sharedPreferences = getSharedPreferences("StepCounterPrefs", Context.MODE_PRIVATE)
        createNotificationChannel()
        startForeground(NOTIFICATION_ID, createNotification())
        setupSensor()
        loadLastStepCount()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        return START_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? {
        return null
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                NOTIFICATION_CHANNEL_ID,
                "Step Counter Service",
                NotificationManager.IMPORTANCE_LOW
            )
            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(channel)
        }
    }

    private fun createNotification(): Notification {
        return NotificationCompat.Builder(this, NOTIFICATION_CHANNEL_ID)
            .setContentTitle("Step Counter")
            .setContentText("Tracking your steps in the background")
            .setSmallIcon(android.R.drawable.ic_menu_directions)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
    }

    private fun setupSensor() {
        sensorManager = getSystemService(Context.SENSOR_SERVICE) as SensorManager
        stepSensor = sensorManager.getDefaultSensor(Sensor.TYPE_STEP_COUNTER)
        if (stepSensor == null) {
            Log.e(TAG, "Step counter sensor not available")
            stopSelf()
            return
        }
        sensorManager.registerListener(this, stepSensor, SensorManager.SENSOR_DELAY_NORMAL)
        Log.d(TAG, "Step counter sensor registered")
    }

    private fun loadLastStepCount() {
        lastStepCount = sharedPreferences.getInt("lastStepCount", -1)
        Log.d(TAG, "Loaded lastStepCount: $lastStepCount")
    }

    private fun saveLastStepCount(stepCount: Int) {
        sharedPreferences.edit().putInt("lastStepCount", stepCount).apply()
        Log.d(TAG, "Saved lastStepCount: $stepCount")
    }

    override fun onSensorChanged(event: SensorEvent) {
        if (event.sensor.type == Sensor.TYPE_STEP_COUNTER) {
            val currentSteps = event.values[0].toInt()
            if (lastStepCount == -1) {
                lastStepCount = currentSteps
                saveLastStepCount(currentSteps)
                return
            }
            val newSteps = if (currentSteps >= lastStepCount) {
                currentSteps - lastStepCount
            } else {
                // Handle sensor reset (e.g., device reboot)
                currentSteps
            }
            lastStepCount = currentSteps
            saveLastStepCount(currentSteps)
            saveStepsToFile(newSteps)
            Log.d(TAG, "New steps detected: $newSteps, Total: $currentSteps")
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {
        Log.d(TAG, "Sensor accuracy changed: $accuracy")
    }

    private fun saveStepsToFile(steps: Int) {
        if (steps <= 0) return
        val date = SimpleDateFormat("yyyy-MM-dd").format(Date())
        val file = File(filesDir, "steps_$date.txt")
        val totalSteps = sharedPreferences.getInt("totalSteps_$date", 0) + steps
        sharedPreferences.edit().putInt("totalSteps_$date", totalSteps).apply()
        file.writeText("$totalSteps\n")
        Log.d(TAG, "Saved steps: $steps, Total for $date: $totalSteps")
    }

    override fun onDestroy() {
        super.onDestroy()
        sensorManager.unregisterListener(this)
        Log.d(TAG, "StepCounterService destroyed")
    }
}