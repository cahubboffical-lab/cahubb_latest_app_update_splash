import 'dart:async';

import 'package:eClassify/app/routes.dart';
import 'package:eClassify/data/repositories/auth_repository.dart';
import 'package:eClassify/ui/screens/widgets/custom_text_form_field.dart';
import 'package:eClassify/ui/screens/widgets/phone_input.dart';
import 'package:eClassify/ui/theme/theme.dart';
import 'package:eClassify/utils/custom_text.dart';
import 'package:eClassify/utils/extensions/extensions.dart';
import 'package:eClassify/utils/helper_utils.dart';
import 'package:eClassify/utils/password_reset_cooldown.dart';
import 'package:eClassify/utils/ui_utils.dart';
import 'package:eClassify/utils/widgets.dart';
import 'package:flutter/material.dart';

class ForgotPasswordBottomSheet extends StatefulWidget {
  final String? prefilledEmail;
  final String? prefilledPhone;
  final String? prefilledRegionCode;
  final bool isEmailMode;

  const ForgotPasswordBottomSheet({
    super.key,
    this.prefilledEmail,
    this.prefilledPhone,
    this.prefilledRegionCode,
    required this.isEmailMode,
  });

  @override
  State<ForgotPasswordBottomSheet> createState() =>
      _ForgotPasswordBottomSheetState();
}

class _ForgotPasswordBottomSheetState extends State<ForgotPasswordBottomSheet> {
  late final TextEditingController _emailController;
  late final FocusNode _focusNode = FocusNode(canRequestFocus: false);
  late final PhoneInputController _phoneInputController;
  final AuthRepository _authRepository = AuthRepository();
  final _formKey = GlobalKey<FormState>();
  late bool _isEmailMode;

  @override
  void initState() {
    super.initState();
    _isEmailMode = widget.isEmailMode;
    _emailController = TextEditingController(text: widget.prefilledEmail ?? '');
    _phoneInputController = PhoneInputController();

    if (widget.prefilledPhone != null && widget.prefilledPhone!.isNotEmpty) {
      _phoneInputController.phoneNumber = widget.prefilledPhone!;
      if (widget.prefilledRegionCode != null) {
        _phoneInputController.regionCode = widget.prefilledRegionCode!;
      }
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _handleEmailReset() async {
    if (!_formKey.currentState!.validate()) return;

    final email = _emailController.text.trim().toLowerCase();
    final identifier = PasswordResetCooldown.emailIdentifier(email);

    if (_showCooldownIfActive(identifier)) return;

    try {
      LoadingWidgets.showLoader(context);

      await _authRepository.requestPasswordReset(type: 'email', email: email);

      await PasswordResetCooldown.start(identifier);

      if (!mounted) return;
      LoadingWidgets.hideLoader(context);

      Navigator.pop(context);

      Navigator.pushNamed(
        context,
        Routes.forgotPasswordOtpVerification,
        arguments: {'mode': 'email', 'email': email},
      );
    } catch (e) {
      if (mounted) LoadingWidgets.hideLoader(context);

      if (!mounted) return;

      HelperUtils.showSnackBarMessage(
        context,
        e.toString(),
        type: MessageType.error,
      );
    }
  }

  Future<void> _handlePhoneReset() async {
    if (!_formKey.currentState!.validate()) return;

    final phoneNumber = _phoneInputController.phoneNumber;
    final phoneCode = _phoneInputController.phoneCode;
    final regionCode = _phoneInputController.regionCode;

    final identifier = PasswordResetCooldown.phoneIdentifier(
      phoneCode,
      phoneNumber,
    );

    if (_showCooldownIfActive(identifier)) return;

    try {
      LoadingWidgets.showLoader(context);

      await _authRepository.requestPasswordReset(
        type: 'phone',
        phoneNumber: phoneNumber,
        countryCode: phoneCode,
      );

      final verificationId = Completer<String>();
      final digitsCode = phoneCode.replaceAll(RegExp(r'[^0-9]'), '');
      final digitsNumber = phoneNumber.replaceAll(RegExp(r'[^0-9]'), '');
      final firebaseNumber =
          '+$digitsCode${digitsNumber.startsWith(digitsCode) ? digitsNumber.substring(digitsCode.length) : digitsNumber}';
      await _authRepository.sendOTP(
        phoneNumber: firebaseNumber,
        onCodeSent: (id) {
          if (!verificationId.isCompleted) verificationId.complete(id);
        },
        onError: (error) {
          if (!verificationId.isCompleted) verificationId.completeError(error);
        },
      );
      final id = await verificationId.future.timeout(
        const Duration(seconds: 90),
      );
      await PasswordResetCooldown.start(identifier);

      if (!mounted) return;
      LoadingWidgets.hideLoader(context);

      Navigator.pop(context);

      Navigator.pushNamed(
        context,
        Routes.forgotPasswordOtpVerification,
        arguments: {
          'mode': 'phone',
          'phoneNumber': phoneNumber,
          'phoneCode': phoneCode,
          'regionCode': regionCode,
          'verificationId': id,
        },
      );
    } catch (e) {
      if (mounted) LoadingWidgets.hideLoader(context);

      if (!mounted) return;

      HelperUtils.showSnackBarMessage(
        context,
        e.toString(),
        type: MessageType.error,
      );
    }
  }

  bool _showCooldownIfActive(String identifier) {
    final remaining = PasswordResetCooldown.remainingFor(identifier);
    if (remaining == Duration.zero) return false;

    final message = 'passwordResetCooldown'
        .translate(context)
        .replaceFirst('{time}', PasswordResetCooldown.format(remaining));
    HelperUtils.showSnackBarMessage(context, message, type: MessageType.error);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CustomText(
                    "forgotPassword".translate(context),
                    fontSize: context.font.extraLarge,
                    fontWeight: FontWeight.w600,
                    color: context.color.textDefaultColor,
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(
                      Icons.close,
                      color: context.color.textDefaultColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              CustomText(
                _isEmailMode
                    ? "forgotSubHeadingTxt".translate(context)
                    : "enterPhoneNumberToResetPassword".translate(context),
                fontSize: context.font.small,
                color: context.color.textLightColor,
              ),
              const SizedBox(height: 24),
              if (_isEmailMode)
                CustomTextFormField(
                  controller: _emailController,
                  focusNode: _focusNode,
                  keyboard: TextInputType.emailAddress,
                  hintText: "emailAddress".translate(context),
                  validator: CustomTextFieldValidator.email,
                )
              else
                PhoneInput(
                  controller: _phoneInputController,
                  focusNode: _focusNode,
                ),
              const SizedBox(height: 24),
              UiUtils.buildButton(
                context,
                buttonTitle: "submit".translate(context),
                radius: 8,
                onPressed: () {
                  if (_isEmailMode) {
                    _handleEmailReset();
                  } else {
                    _handlePhoneReset();
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
