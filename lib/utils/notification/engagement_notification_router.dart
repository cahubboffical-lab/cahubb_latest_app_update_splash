import 'package:eClassify/app/routes.dart';
import 'package:eClassify/ui/screens/home/widgets/home_search.dart';
import 'package:flutter/material.dart';

class EngagementNotificationRouter {
  const EngagementNotificationRouter._();

  static bool handle(BuildContext context, Map<String, dynamic> data) {
    final type = data['type']?.toString();

    if (type != 'engagement-reminder') {
      return false;
    }

    final route = data['route']?.toString() ?? data['interest_key']?.toString();

    switch (route) {
      case 'car_inspection':
        Navigator.pushNamed(context, Routes.carInspectionServiceScreen);
        return true;

      case 'car_finance':
        Navigator.pushNamed(context, Routes.carFinanceScreen);
        return true;

      case 'motors':
        homeQuickFilterIndex.value = 0;
        Navigator.pushNamedAndRemoveUntil(
          context,
          Routes.main,
          (route) => false,
        );
        return true;

      case 'electronics':
        homeQuickFilterIndex.value = 1;
        Navigator.pushNamedAndRemoveUntil(
          context,
          Routes.main,
          (route) => false,
        );
        return true;

      case 'property':
        homeQuickFilterIndex.value = 2;
        Navigator.pushNamedAndRemoveUntil(
          context,
          Routes.main,
          (route) => false,
        );
        return true;
    }

    return false;
  }
}
