import 'package:flutter/material.dart';

import '../../../../core/routes/app_routes.dart';
import '../controllers/home_tab_controller.dart';
import 'ai_assistant_sheet.dart';

/// Shared bottom-nav tap handler for secondary pages outside [HomePage].
void handleSecondaryBottomNavTap(
  BuildContext context,
  int index, {
  required int currentIndex,
  bool popOnCurrent = false,
}) {
  if (index == currentIndex) {
    if (popOnCurrent) {
      Navigator.maybePop(context);
    }
    return;
  }

  switch (index) {
    case 0:
      HomeTabController.instance.resetToHome();
      if (Navigator.canPop(context)) {
        Navigator.popUntil(context, (route) => route.isFirst);
      } else {
        Navigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.home,
          (route) => false,
        );
      }
      break;
    case 1:
      if (Navigator.canPop(context)) {
        HomeTabController.instance.selectTab(1);
        Navigator.popUntil(context, (route) => route.isFirst);
      } else {
        Navigator.pushNamed(context, AppRoutes.menu);
      }
      break;
    case 2:
      showAiAssistantSheet(context);
      break;
    case 3:
      if (Navigator.canPop(context)) {
        Navigator.pushReplacementNamed(context, AppRoutes.account);
      } else {
        Navigator.pushNamed(context, AppRoutes.account);
      }
      break;
  }
}

