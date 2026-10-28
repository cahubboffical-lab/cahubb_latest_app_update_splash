import 'dart:async';
import 'dart:io';

import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';
import 'package:eClassify/app/routes.dart';
import 'package:eClassify/data/cubits/auth/authentication_cubit.dart';
import 'package:eClassify/data/repositories/auth_repository.dart';
import 'package:eClassify/ui/theme/theme.dart';
import 'package:eClassify/utils/app_icon.dart';
import 'package:eClassify/utils/custom_text.dart';
import 'package:eClassify/utils/extensions/extensions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:url_launcher/url_launcher_string.dart';

class EmailVerificationScreen extends StatefulWidget {
  final String email;
  final String password;
  final String firebaseUserId;
  final String? name;

  EmailVerificationScreen({
    super.key,
    required this.email,
    required this.password,
    required this.firebaseUserId,
    this.name,
  });

  @override
  State<EmailVerificationScreen> createState() =>
      _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen> {
  final AuthRepository _authRepository = AuthRepository();

  Timer? timer;
  bool isVerified = false;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    initFunction();
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void initFunction() {
    timer = Timer.periodic(const Duration(seconds: 3), (timer) async {
      if (_syncing) return;
      try {
        await FirebaseAuth.instance.currentUser?.reload();
      } catch (_) {
        return;
      }
      final emailVerified = FirebaseAuth.instance.currentUser?.emailVerified;
      if (emailVerified == true && !_syncing) {
        _syncing = true;
        timer.cancel();

        try {
          await _authRepository.numberLoginWithApi(
            uid: widget.firebaseUserId,
            type: 'email',
            email: widget.email.trim().toLowerCase(),
            password: widget.password,
            name: widget.name,
          );

          if (!mounted) return;

          isVerified = true;
          setState(() {});

          Navigator.pushNamedAndRemoveUntil(
            context,
            Routes.login,
            (route) => false,
            arguments: {'email': widget.email},
          );
        } catch (e) {
          _syncing = false;
          debugPrint('Email backend sync failed: $e');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Email verified, but account sync failed. Please try again.',
                ),
              ),
            );
            initFunction();
          }
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Scaffold(
        body: BlocConsumer<AuthenticationCubit, AuthenticationState>(
          listener: (context, state) async {
            if (state is AuthenticationSuccess) {}

            if (state is AuthenticationFail) {}
          },
          builder: (context, state) {
            if (state is AuthenticationInProcess) {
              return const Center(child: CircularProgressIndicator());
            }
            if (state is AuthenticationSuccess) {
              return Padding(
                padding: const EdgeInsets.all(18.0),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SvgPicture.asset(AppIcons.verificationMail),
                      const SizedBox(height: 38),
                      CustomText(
                        "youHaveGotEmail".translate(context),
                        fontSize: context.font.extraLarge,
                        fontWeight: FontWeight.w600,
                      ),
                      const SizedBox(height: 14),
                      CustomText("clickLinkInYourEmail".translate(context)),
                      const SizedBox(height: 58),
                      MaterialButton(
                        onPressed: () {
                          if (!isVerified) {
                            openEmailAppToList();
                          }
                        },
                        elevation: 0,
                        minWidth: double.infinity,
                        height: 46,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        color: isVerified
                            ? context.color.territoryColor
                            : context.color.textLightColor,
                        child: CustomText(
                          isVerified
                              ? "verified".translate(context)
                              : "checkMail".translate(context),
                          color: context.color.buttonColor,
                          fontSize: context.font.large,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }
            if (state is AuthenticationFail) {
              return Center(
                child: CustomText(state.errorKey.translate(context).toString()),
              );
            }

            return Container();
          },
        ),
      ),
    );
  }

  void openEmailAppToList() async {
    if (Platform.isAndroid) {
      AndroidIntent intent = AndroidIntent(
        action: 'android.intent.action.MAIN',
        category: 'android.intent.category.APP_EMAIL',
        flags: [Flag.FLAG_ACTIVITY_NEW_TASK],
      );

      intent.launch();
    } else if (Platform.isIOS) {
      await launchUrlString("message://");
    }
  }
}
