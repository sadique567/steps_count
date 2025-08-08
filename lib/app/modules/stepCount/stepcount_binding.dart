import 'package:fitness_tracking_app/app/modules/stepCount/stepcount_controller.dart';
import 'package:get/get.dart';

class StepcountBinding extends Bindings{
  @override
  void dependencies() {
Get.put(StepcountController());

  }
}