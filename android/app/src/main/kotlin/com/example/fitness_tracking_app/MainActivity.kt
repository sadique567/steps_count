package com.example.fitness_tracking_app

import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.hardware.Sensor
import android.hardware.SensorManager
import android.os.PowerManager
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "step_counter_channel"
    private val TAG = "StepCounter"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "checkStepCounterSensor" -> {
                    val isSensorAvailable = checkStepCounterSensor()
                    result.success(isSensorAvailable)
                }
                "startStepCounterService" -> {
                    startStepCounterService()
                    result.success(true)
                }
                "stopStepCounterService" -> {
                    stopStepCounterService()
                    result.success(true)
                }
                "isStepCounterServiceRunning" -> {
                    val isRunning = isServiceRunning()
                    result.success(isRunning)
                }
                "isIgnoringBatteryOptimizations" -> {
                    val isIgnoring = isIgnoringBatteryOptimizations()
                    result.success(isIgnoring)
                }
                "requestIgnoreBatteryOptimizations" -> {
                    requestIgnoreBatteryOptimizations()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun checkStepCounterSensor(): Boolean {
        val sensorManager = getSystemService(Context.SENSOR_SERVICE) as SensorManager
        val stepSensor = sensorManager.getDefaultSensor(Sensor.TYPE_STEP_COUNTER)
        return if (stepSensor == null) {
            Log.e(TAG, "Step counter sensor not available")
            false
        } else {
            Log.d(TAG, "Step counter sensor available")
            true
        }
    }

    private fun startStepCounterService() {
        val intent = Intent(this, StepCounterService::class.java)
        startForegroundService(intent)
        Log.d(TAG, "StepCounterService started")
    }

    private fun stopStepCounterService() {
        val intent = Intent(this, StepCounterService::class.java)
        stopService(intent)
        Log.d(TAG, "StepCounterService stopped")
    }

    private fun isServiceRunning(): Boolean {
        val manager = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        for (service in manager.getRunningServices(Integer.MAX_VALUE)) {
            if (StepCounterService::class.java.name == service.service.className) {
                Log.d(TAG, "StepCounterService is running")
                return true
            }
        }
        Log.d(TAG, "StepCounterService is not running")
        return false
    }

    private fun isIgnoringBatteryOptimizations(): Boolean {
        val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
        return powerManager.isIgnoringBatteryOptimizations(packageName)
    }

    private fun requestIgnoreBatteryOptimizations() {
        val intent = Intent(android.provider.Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
        intent.data = android.net.Uri.parse("package:$packageName")
        startActivity(intent)
    }
}