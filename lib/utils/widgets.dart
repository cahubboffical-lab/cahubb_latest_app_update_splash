import 'package:eClassify/ui/theme/theme.dart';
import 'package:eClassify/utils/extensions/extensions.dart';
import 'package:eClassify/utils/ui_utils.dart';
import 'package:flutter/material.dart';

class LoadingWidgets {
  static bool isLoadingShowing = false;

  static void showLoader(BuildContext context) async {
    if (isLoadingShowing) return;

    isLoadingShowing = true;

    showDialog(
      context: context,
      barrierDismissible: false,
      useSafeArea: true,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;

        return AnnotatedRegion(
          value: UiUtils.getSystemUiOverlayStyle(
            context: context,
            statusBarColor: Colors.transparent,
          ),
          child: SafeArea(
            child: PopScope(
              canPop: false,
              child: Center(
                child: Container(
                  width: 130,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF202020) : Colors.white,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(
                        'assets/svg/Logo/ca_hubb_logo.png',
                        width: 64,
                        height: 64,
                        fit: BoxFit.contain,
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: 25,
                        height: 25,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: context.color.territoryColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  static void hideLoader(BuildContext context) {
    if (!isLoadingShowing) return;

    isLoadingShowing = false;

    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }
}
