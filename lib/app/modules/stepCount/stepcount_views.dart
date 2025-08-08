import 'package:fitness_tracking_app/app/modules/stepCount/stepcount_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get/get_state_manager/src/rx_flutter/rx_obx_widget.dart';
import 'package:get/get_state_manager/src/simple/get_view.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';

class StepcountViews extends GetView<StepcountController> {
  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final progress = controller.dailyGoal.value > 0
          ? controller.steps.value / controller.dailyGoal.value
          : 0.0;

      return Scaffold(
        appBar: AppBar(
          title: Text("Step Counter"),
          backgroundColor: Colors.teal,
          actions: controller.isPermissionGranted.value
              ? [
                  IconButton(
                    onPressed: () => controller.showGoalDialog(context),
                    icon: Icon(Icons.settings),
                  ),
                ]
              : [],
        ),
        body: controller.isLoading.value
            ? Center(child: CircularProgressIndicator())
            : !controller.isPermissionGranted.value
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      "Permission Required",
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: controller.checkPermission,
                      child: Text("Grant Permission"),
                    ),
                  ],
                ),
              )
            : SingleChildScrollView(
                child: Padding(
                  padding: EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      // Progress Circle
                      CircularPercentIndicator(
                        radius: 100.0,
                        lineWidth: 12.0,
                        percent: progress.clamp(0.0, 1.0),
                        center: Text(
                          "${controller.steps.value}\nSteps",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        progressColor: Colors.teal,
                        backgroundColor: Colors.grey.shade200,
                      ),
                      SizedBox(height: 20),
                      // Stats Card
                      Card(
                        elevation: 4,
                        child: Padding(
                          padding: EdgeInsets.all(16.0),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  _buildStatItem(
                                    "Calories",
                                    "${controller.calorise.value.toStringAsFixed(1)} kcal",
                                    Icons.local_fire_department,
                                  ),
                                  _buildStatItem(
                                    "Distance",
                                    "${controller.distance.value.toStringAsFixed(2)} km",
                                    Icons.directions_walk,
                                  ),
                                ],
                              ),
                              SizedBox(height: 16),
                              _buildStatItem(
                                "Goal",
                                "${controller.dailyGoal.value} steps",
                                Icons.flag,
                              ),
                              SizedBox(height: 16),
                              _buildStatItem(
                                "Status",
                                controller.status.value.capitalizeFirst!,
                                Icons.directions_run,
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(height: 20),
                      // Weekly Progress
                      Text(
                        "Weekly Progress",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 10),
                      Container(
                        height: 200,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: controller.weeklyData.length,
                          itemBuilder: (context, index) {
                            final data = controller.weeklyData[index];
                            final steps = data['steps'] as int;
                            final goal = controller.dailyGoal.value;
                            final progress = goal > 0
                                ? (steps / goal).toDouble().clamp(0.0, 1.0)
                                : 0.0;
                            return Container(
                              width: 100,
                              margin: EdgeInsets.symmetric(horizontal: 4),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Container(
                                    height: 100 * progress,
                                    color: Colors.teal,
                                  ),
                                  SizedBox(height: 8),
                                  Text(
                                    "${data['steps']}",
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(data['day']),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      );
    });
  }

  Widget _buildStatItem(String title, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: Colors.teal, size: 30),
        SizedBox(height: 8),
        Text(
          title,
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        Text(value, style: TextStyle(fontSize: 14)),
      ],
    );
  }
}
