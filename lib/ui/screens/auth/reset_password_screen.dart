import 'package:eClassify/app/routes.dart';
import 'package:eClassify/data/cubits/auth/reset_password_cubit.dart';
import 'package:eClassify/ui/screens/widgets/custom_text_form_field.dart';
import 'package:eClassify/ui/theme/theme.dart';
import 'package:eClassify/utils/custom_text.dart';
import 'package:eClassify/utils/extensions/extensions.dart';
import 'package:eClassify/utils/helper_utils.dart';
import 'package:eClassify/utils/ui_utils.dart';
import 'package:eClassify/utils/validator.dart';
import 'package:eClassify/utils/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({
    super.key,
    required this.mode,
    required this.resetToken,
    this.email,
    this.phoneNumber,
    this.phoneCode,
    this.regionCode,
  });

  final String mode;
  final String resetToken;
  final String? email;
  final String? phoneNumber;
  final String? phoneCode;
  final String? regionCode;

  static MaterialPageRoute route(RouteSettings settings) {
    final args =
        (settings.arguments as Map?)?.cast<String, dynamic>() ??
        <String, dynamic>{};

    return MaterialPageRoute(
      settings: settings,
      builder: (_) => ResetPasswordScreen(
        mode: args['mode']?.toString() ?? 'phone',
        resetToken: args['resetToken']?.toString() ?? '',
        email: args['email']?.toString(),
        phoneNumber: args['phoneNumber']?.toString(),
        phoneCode: args['phoneCode']?.toString(),
        regionCode: args['regionCode']?.toString(),
      ),
    );
  }

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _hidePassword = true;
  bool _hideConfirmPassword = true;

  @override
  void dispose() {
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String? _validatePassword(String? value) {
    return Validator.validateStrongPassword(value, context: context);
  }

  String? _validateConfirmPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please confirm your password';
    }

    if (value != _newPasswordController.text) {
      return 'Passwords do not match';
    }

    return null;
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    context.read<ResetPasswordCubit>().resetPassword(
      mode: widget.mode,
      resetToken: widget.resetToken,
      newPassword: _newPasswordController.text.trim(),
      email: widget.email,
      phoneNumber: widget.phoneNumber,
      countryCode: widget.phoneCode,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.color.backgroundColor,
      body: SafeArea(
        child: BlocConsumer<ResetPasswordCubit, ResetPasswordState>(
          listener: (context, state) {
            if (state is ResetPasswordInProgress) {
              LoadingWidgets.showLoader(context);
            } else {
              LoadingWidgets.hideLoader(context);
            }

            if (state is ResetPasswordSuccess) {
              HelperUtils.showSnackBarMessage(
                context,
                'Password reset successfully. Please login with your new password.',
                type: MessageType.success,
              );

              Navigator.of(context).pushNamedAndRemoveUntil(
                Routes.login,
                (route) => false,
                arguments: {if (widget.mode == 'email') 'email': widget.email},
              );
            }

            if (state is ResetPasswordFailure) {
              HelperUtils.showSnackBarMessage(
                context,
                state.errorMessage,
                type: MessageType.error,
              );
            }
          },
          builder: (context, state) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 45, 20, 30),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CustomText(
                      'Create new password',
                      fontSize: context.font.extraLarge,
                      fontWeight: FontWeight.w700,
                    ),
                    const SizedBox(height: 10),
                    CustomText(
                      'Enter a new password for your CA HUBB account.',
                      color: context.color.textLightColor,
                    ),
                    const SizedBox(height: 36),
                    CustomTextFormField(
                      hintText: 'New Password',
                      controller: _newPasswordController,
                      validatorFunction: _validatePassword,
                      obscureText: _hidePassword,
                      suffix: IconButton(
                        onPressed: () {
                          setState(() {
                            _hidePassword = !_hidePassword;
                          });
                        },
                        icon: Icon(
                          _hidePassword
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    CustomTextFormField(
                      hintText: 'Confirm Password',
                      controller: _confirmPasswordController,
                      validatorFunction: _validateConfirmPassword,
                      obscureText: _hideConfirmPassword,
                      suffix: IconButton(
                        onPressed: () {
                          setState(() {
                            _hideConfirmPassword = !_hideConfirmPassword;
                          });
                        },
                        icon: Icon(
                          _hideConfirmPassword
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                      ),
                    ),
                    const SizedBox(height: 34),
                    UiUtils.buildButton(
                      context,
                      buttonTitle: 'Save New Password',
                      radius: 10,
                      onPressed: _submit,
                      isInProgress: state is ResetPasswordInProgress,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
