import 'package:eClassify/ui/theme/theme.dart';
import 'package:eClassify/utils/extensions/extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

const List<Map<String, String>> kOnboardingList = [
  {
    'image': 'assets/svg/Illustrators/onbo_a.svg',
    'title': 'onboarding_1_title',
    'description': 'onboarding_1_des',
  },
  {
    'image': 'assets/svg/Illustrators/onbo_b.svg',
    'title': 'onboarding_2_title',
    'description': 'onboarding_2_des',
  },
  {
    'image': 'assets/svg/Illustrators/onbo_c.svg',
    'title': 'onboarding_3_title',
    'description': 'onboarding_3_des',
  },
];

class OnboardingPageView extends StatelessWidget {
  final PageController controller;

  const OnboardingPageView({required this.controller, super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return PageView.builder(
      controller: controller,
      itemCount: kOnboardingList.length,
      itemBuilder: (context, index) {
        final data = kOnboardingList[index];

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              const SizedBox(height: 8),

              // CA HUBB branding
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : const Color(0xFFF4F6F9),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: context.color.borderColor.withValues(alpha: 0.7),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SvgPicture.asset(
                      'assets/svg/Logo/company_logo.svg',
                      width: 28,
                      height: 28,
                    ),
                    const SizedBox(width: 9),
                    Text(
                      'CA HUBB',
                      style: TextStyle(
                        color: context.color.textDefaultColor,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 26),

              Expanded(
                flex: 6,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(26),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF202020)
                        : const Color(0xFFF7F8FA),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: context.color.borderColor.withValues(alpha: 0.65),
                    ),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: context.color.territoryColor.withValues(
                              alpha: isDark ? 0.10 : 0.08,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 8,
                        bottom: 12,
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: context.color.territoryColor.withValues(
                              alpha: isDark ? 0.08 : 0.06,
                            ),
                          ),
                        ),
                      ),
                      SvgPicture.asset(
                        data['image']!,
                        fit: BoxFit.contain,
                        width: double.infinity,
                        height: double.infinity,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 30),

              Text(
                data['title']!.translate(context),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.color.textDefaultColor,
                  fontSize: 29,
                  height: 1.15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),

              const SizedBox(height: 14),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  data['description']!.translate(context),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: context.color.textLightColor,
                    fontSize: 16,
                    height: 1.55,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),

              const Spacer(),
            ],
          ),
        );
      },
    );
  }
}
