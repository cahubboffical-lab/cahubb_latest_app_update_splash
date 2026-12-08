import 'package:eClassify/ui/theme/theme.dart';
import 'package:eClassify/utils/custom_text.dart';
import 'package:eClassify/utils/extensions/extensions.dart';
import 'package:flutter/material.dart';

class NoDataFound extends StatelessWidget {
  final double? height;
  final String? mainMessage;
  final String? subMessage;
  final VoidCallback? onTap;
  final double? mainMsgStyle;
  final double? subMsgStyle;
  final bool? showImage;
  final bool? showBtn;
  final String? btnName;

  const NoDataFound({
    super.key,
    this.onTap,
    this.height,
    this.mainMessage,
    this.subMessage,
    this.mainMsgStyle,
    this.subMsgStyle,
    this.showImage,
    this.showBtn = false,
    this.btnName,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableHeight = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : MediaQuery.sizeOf(context).height * 0.50;

        return SizedBox(
          width: double.infinity,
          height: availableHeight,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 340),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (showImage != false) ...[
                      Container(
                        width: height ?? 112,
                        height: height ?? 112,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              context.color.territoryColor.withValues(
                                alpha: 0.14,
                              ),
                              context.color.territoryColor.withValues(
                                alpha: 0.04,
                              ),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: context.color.territoryColor.withValues(
                              alpha: 0.12,
                            ),
                          ),
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Positioned(
                              right: 17,
                              top: 16,
                              child: Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: context.color.territoryColor
                                      .withValues(alpha: 0.22),
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                            Positioned(
                              left: 18,
                              bottom: 17,
                              child: Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: context.color.territoryColor
                                      .withValues(alpha: 0.18),
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.search_off_rounded,
                              size: 46,
                              color: context.color.territoryColor,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],

                    CustomText(
                      mainMessage ?? "nodatafound".translate(context),
                      fontSize: mainMsgStyle ?? context.font.large,
                      color: context.color.textDefaultColor,
                      fontWeight: FontWeight.w700,
                      textAlign: TextAlign.center,
                    ),

                    const SizedBox(height: 10),

                    CustomText(
                      subMessage ?? "sorryLookingFor".translate(context),
                      fontSize: subMsgStyle ?? context.font.normal,
                      textAlign: TextAlign.center,
                      color: context.color.textLightColor,
                    ),

                    if (showBtn == true && onTap != null) ...[
                      const SizedBox(height: 22),
                      SizedBox(
                        width: 180,
                        child: OutlinedButton.icon(
                          onPressed: onTap,
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: Text(
                            (btnName != null && btnName!.trim().isNotEmpty)
                                ? btnName!
                                : "retry".translate(context),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: context.color.territoryColor,
                            side: BorderSide(
                              color: context.color.territoryColor.withValues(
                                alpha: 0.35,
                              ),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
