import 'package:fitness_tracking_app/app/modules/stepCount/stepcount_binding.dart';
import 'package:fitness_tracking_app/app/modules/stepCount/stepcount_views.dart';
import 'package:get/get_navigation/src/routes/get_route.dart';

part 'app_router.dart';

class AppPages {
  AppPages._();

  static const INITIAL_SCREEN = _Path.STEP_COUNT;

  static final appRoutes = [
    GetPage(
      name: _Path.STEP_COUNT,
      page: () => StepcountViews(),
      binding: StepcountBinding(),
    ),
  ];
}
