import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StepcountController extends GetxController {
  static const platform = MethodChannel('step_counter_channel');
  StreamSubscription<PedestrianStatus>? pedestrianSubscription;
  StreamSubscription<StepCount>? stepCountSubscription;

  // Observable variables for reactive UI
  var status = "stopped".obs;
  var steps = 0.obs;
  var todaySteps = 0.obs;
  var isWalking = false.obs;
  var isInitialized = false.obs;
  var isPermissionGranted = false.obs;
  var isLoading = false.obs;
  var calorise = 0.0.obs;
  var distance = 0.0.obs;
  var dailyGoal = 1000.obs;
  var weeklyData = <Map<String, dynamic>>[].obs;
  var isStepCountingSupported = true.obs;

  @override
  void onInit() {
    super.onInit();
    checkPermission();
    promptBatteryOptimization();
  }

  @override
  void onClose() {
    pedestrianSubscription?.cancel();
    stepCountSubscription?.cancel();
    super.onClose();
  }

  Future<void> checkPermission() async {
    isLoading.value = true;
    final status = await Permission.activityRecognition.request();
    isPermissionGranted.value = status == PermissionStatus.granted;
    if (status == PermissionStatus.denied) {
      Get.snackbar(
        'Permission Denied',
        'Please grant activity recognition permission to track steps.',
      );
    } else if (status == PermissionStatus.permanentlyDenied) {
      Get.snackbar(
        'Permission Denied',
        'Please enable activity recognition in settings.',
      );
      await openAppSettings();
    }
    if (isPermissionGranted.value) {
      await initializeApp();
    }
    isLoading.value = false;
    update();
  }

  Future<void> promptBatteryOptimization() async {
    if (Platform.isAndroid) {
      try {
        final bool isIgnoringBatteryOptimizations = await platform.invokeMethod(
          'isIgnoringBatteryOptimizations',
        );
        if (!isIgnoringBatteryOptimizations) {
          Get.snackbar(
            'Battery Optimization',
            'Please disable battery optimization for this app to ensure background step tracking.',
            snackPosition: SnackPosition.BOTTOM,
            duration: Duration(seconds: 5),
            mainButton: TextButton(
              onPressed: () async {
                await platform.invokeMethod(
                  'requestIgnoreBatteryOptimizations',
                );
              },
              child: Text('Open Settings'),
            ),
          );
        }
      } catch (e) {
        print('Error checking battery optimization: $e');
      }
    }
  }

  Future<bool> checkStepCounterSensor() async {
    try {
      final bool isSensorAvailable = await platform.invokeMethod(
        'checkStepCounterSensor',
      );
      return isSensorAvailable;
    } catch (e) {
      print('Error checking step counter sensor: $e');
      return false;
    }
  }

  Future<bool> isServiceRunning() async {
    try {
      final bool isRunning = await platform.invokeMethod(
        'isStepCounterServiceRunning',
      );
      return isRunning;
    } catch (e) {
      print('Error checking service status: $e');
      return false;
    }
  }

  Future<void> startStepCounterService() async {
    try {
      await platform.invokeMethod('startStepCounterService');
      print('StepCounterService started');
    } catch (e) {
      print('Error starting step counter service: $e');
    }
  }

  Future<void> stopStepCounterService() async {
    try {
      await platform.invokeMethod('stopStepCounterService');
      print('StepCounterService stopped');
    } catch (e) {
      print('Error stopping step counter service: $e');
    }
  }

  Future<int> getHistoricalSteps() async {
    if (Platform.isIOS) {
      try {
        final int steps = await platform.invokeMethod('getHistoricalSteps');
        return steps;
      } catch (e) {
        print('Error getting historical steps: $e');
        return 0;
      }
    }
    return 0;
  }

  Future<void> initializeApp() async {
    try {
      await cleanOldStepFiles();
      await loaddailyData();
      await loadTodaySteps();
      isStepCountingSupported.value = await checkStepCounterSensor();
      if (!isStepCountingSupported.value) {
        Get.snackbar(
          'Unsupported Device',
          'Step counting is not supported on this device.',
        );
        isInitialized.value = false;
        return;
      }
      if (!(await isServiceRunning())) {
        await startStepCounterService();
      }
      await setupMovementDetection();
      isInitialized.value = true;
    } catch (e) {
      Get.snackbar('Error', 'Failed to initialize app: $e');
      isInitialized.value = false;
    }
    update();
  }

  Future<void> setupMovementDetection() async {
    try {
      if (!isStepCountingSupported.value) {
        Get.snackbar(
          'Unsupported Device',
          'Step counting is not supported on this device.',
        );
        isInitialized.value = false;
        return;
      }

      pedestrianSubscription = Pedometer.pedestrianStatusStream.listen(
        (PedestrianStatus event) {
          status.value = event.status;
          isWalking.value = event.status == 'walking';
          print('Pedestrian status: ${event.status}');
        },
        onError: (error) {
          print('Pedestrian status error: $error');
          Get.snackbar('Error', 'Movement detection error: $error');
          isInitialized.value = false;
        },
      );

      stepCountSubscription = Pedometer.stepCountStream.listen(
        (StepCount event) {
          steps.value = event.steps;
          todaySteps.value = event.steps;
          calculateMetrics();
          savedSteps();
          print('Step count: ${event.steps}');
        },
        onError: (error) {
          print('Step count error: $error');
          Get.snackbar('Error', 'Step count error: $error');
          isInitialized.value = false;
        },
      );
    } catch (err) {
      print('Setup movement detection error: $err');
      Get.snackbar('Error', 'Failed to set up step detection: $err');
      isInitialized.value = false;
    }
    update();
  }

  void calculateMetrics() {
    calorise.value = steps.value * 0.04;
    distance.value = (steps.value * 0.762) / 1000;
    update();
  }

  String getDateKey() {
    return DateFormat('yyyy-MM-dd').format(DateTime.now());
  }

  Future<void> loadTodaySteps() async {
    final prefs = await SharedPreferences.getInstance();
    final today = getDateKey();
    final lastDate = prefs.getString('lastDate') ?? "";

    if (lastDate == today) {
      todaySteps.value = prefs.getInt("steps_$today") ?? 0;
      steps.value = todaySteps.value;
    } else {
      todaySteps.value = 0;
      steps.value = 0;
      await prefs.setString("lastDate", today);
      await prefs.setInt("steps_$today", 0);
    }

    if (isStepCountingSupported.value) {
      if (Platform.isAndroid) {
        final dir = await getApplicationDocumentsDirectory();
        final file = File('${dir.path}/steps_$today.txt');
        if (await file.exists()) {
          final lines = await file.readAsLines();
          final serviceSteps = lines.fold<int>(
            0,
            (sum, line) => sum + (int.tryParse(line) ?? 0),
          );
          if (serviceSteps > steps.value) {
            steps.value = serviceSteps;
            todaySteps.value = serviceSteps;
            await savedSteps();
          }
        }
      } else if (Platform.isIOS) {
        final historicalSteps = await getHistoricalSteps();
        if (historicalSteps > steps.value) {
          steps.value = historicalSteps;
          todaySteps.value = historicalSteps;
          await savedSteps();
        }
      }
    }

    calculateMetrics();
    update();
  }

  Future<void> savedSteps() async {
    final prefs = await SharedPreferences.getInstance();
    final today = getDateKey();
    await prefs.setInt("steps_$today", steps.value);
    await prefs.setString('lastDate', today);
    update();
  }

  Future<void> loaddailyData() async {
    final prefs = await SharedPreferences.getInstance();
    dailyGoal.value = prefs.getInt('dailyGoal') ?? 1000;
    await loadWeeklyData();
    update();
  }

  Future<void> loadWeeklyData() async {
    final prefs = await SharedPreferences.getInstance();
    List<Map<String, dynamic>> weekData = [];
    for (int i = 6; i >= 0; i--) {
      final date = DateTime.now().subtract(Duration(days: i));
      final dateStr = DateFormat('yyyy-MM-dd').format(date);
      final steps = prefs.getInt('steps_$dateStr') ?? 0;

      weekData.add({
        'date': date,
        'steps': steps,
        'day': DateFormat('E').format(date),
      });
    }
    weeklyData.assignAll(weekData);
    update();
  }

  Future<void> cleanOldStepFiles() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final files = dir.listSync();
      final today = getDateKey();
      for (var file in files) {
        if (file is File &&
            file.path.contains('steps_') &&
            !file.path.contains(today)) {
          await file.delete();
        }
      }
    } catch (e) {
      print('Error cleaning old step files: $e');
    }
  }

  void showGoalDialog(BuildContext context) {
    final controller = TextEditingController(text: dailyGoal.value.toString());
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Set Daily Goal"),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: "Daily Steps Goal",
            hintText: "Enter steps goal",
          ),
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final newGoal = int.tryParse(controller.text) ?? 1000;
              dailyGoal.value = newGoal;
              final prefs = await SharedPreferences.getInstance();
              await prefs.setInt('dailyGoal', newGoal);
              Get.back();
              update();
            },
            child: Text("Set Goal"),
          ),
        ],
      ),
    );
  }

  void showManualStepInputDialog(BuildContext context) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Enter Steps"),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: "Steps"),
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final newSteps = int.tryParse(controller.text) ?? 0;
              steps.value += newSteps;
              todaySteps.value += newSteps;
              calculateMetrics();
              savedSteps();
              Get.back();
            },
            child: Text("Add Steps"),
          ),
        ],
      ),
    );
  }
}
