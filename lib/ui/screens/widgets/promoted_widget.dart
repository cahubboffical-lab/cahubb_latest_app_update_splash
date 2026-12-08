import 'package:eClassify/utils/custom_text.dart';
import 'package:eClassify/utils/extensions/extensions.dart';
import 'package:flutter/material.dart';

enum PromoteCardType { text, icon }

class PromotedCard extends StatelessWidget {
  const PromotedCard({required this.type, this.color, super.key});

  final PromoteCardType type;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final background = color ?? const Color(0xFF244A85);

    if (type == PromoteCardType.icon) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(7),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.workspace_premium_rounded,
              color: Colors.white,
              size: 13,
            ),
            const SizedBox(width: 4),
            CustomText(
              'featured'.translate(context),
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: context.font.smaller,
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.workspace_premium_rounded,
            color: Colors.white,
            size: 14,
          ),
          const SizedBox(width: 5),
          CustomText(
            'featured'.translate(context),
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: context.font.small,
          ),
        ],
      ),
    );
  }
}
