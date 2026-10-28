import 'dart:async';

import 'package:eClassify/app/routes.dart';
import 'package:eClassify/data/repositories/auth_repository.dart';
import 'package:eClassify/ui/theme/theme.dart';
import 'package:eClassify/utils/custom_text.dart';
import 'package:eClassify/utils/extensions/extensions.dart';
import 'package:eClassify/utils/helper_utils.dart';
import 'package:eClassify/utils/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sms_autofill/sms_autofill.dart';

class ForgotPasswordOtpVerificationScreen extends StatefulWidget {
  const ForgotPasswordOtpVerificationScreen({
    super.key,
    required this.mode,
    this.email,
    this.phoneNumber,
    this.phoneCode,
    this.regionCode,
    this.verificationId,
  });

  final String mode;
  final String? email;
  final String? phoneNumber;
  final String? phoneCode;
  final String? regionCode;
  final String? verificationId;

  static MaterialPageRoute route(RouteSettings settings) {
    final args =
        (settings.arguments as Map?)?.cast<String, dynamic>() ??
        <String, dynamic>{};

    return MaterialPageRoute(
      settings: settings,
      builder: (_) => ForgotPasswordOtpVerificationScreen(
        mode: args['mode']?.toString() ?? 'phone',
        email: args['email']?.toString(),
        phoneNumber: args['phoneNumber']?.toString(),
        phoneCode: args['phoneCode']?.toString(),
        regionCode: args['regionCode']?.toString(),
        verificationId: args['verificationId']?.toString(),
      ),
    );
  }

  @override
  State<ForgotPasswordOtpVerificationScreen> createState() =>
      _ForgotPasswordOtpVerificationScreenState();
}

class _ForgotPasswordOtpVerificationScreenState
    extends State<ForgotPasswordOtpVerificationScreen> {
  final AuthRepository _repository = AuthRepository();

  String _otp = '';
  String? _verificationId;
  Timer? _timer;
  int _seconds = 60;
  int _resendCount = 0;
  bool _busy = false;

  bool get _isEmail => widget.mode == 'email';

  String get _destination => _isEmail
      ? (widget.email ?? '')
      : '${widget.phoneCode ?? ''} ${widget.phoneNumber ?? ''}';

  @override
  void initState() {
    super.initState();
    _verificationId = widget.verificationId;
    _startTimer(60);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer(int seconds) {
    _timer?.cancel();

    setState(() {
      _seconds = seconds;
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (_seconds <= 1) {
        timer.cancel();
        setState(() => _seconds = 0);
      } else {
        setState(() => _seconds--);
      }
    });
  }

  Future<void> _resend() async {
    if (_seconds > 0 || _busy) return;

    setState(() => _busy = true);
    LoadingWidgets.showLoader(context);

    try {
      if (_isEmail) {
        await _repository.requestPasswordReset(
          type: 'email',
          email: widget.email,
        );
      } else {
        final completer = Completer<String>();
        final code = (widget.phoneCode ?? '').replaceAll(RegExp(r'[^0-9]'), '');
        final number = (widget.phoneNumber ?? '').replaceAll(
          RegExp(r'[^0-9]'),
          '',
        );
        final fullNumber =
            '+$code${number.startsWith(code) ? number.substring(code.length) : number}';
        await _repository.sendOTP(
          phoneNumber: fullNumber,
          onCodeSent: (id) {
            if (!completer.isCompleted) completer.complete(id);
          },
          onError: (e) {
            if (!completer.isCompleted) completer.completeError(e);
          },
        );
        _verificationId = await completer.future.timeout(
          const Duration(seconds: 90),
        );
      }

      if (!mounted) return;

      LoadingWidgets.hideLoader(context);

      _resendCount++;

      final nextSeconds = switch (_resendCount) {
        1 => 120,
        2 => 180,
        _ => 300,
      };

      _startTimer(nextSeconds);

      HelperUtils.showSnackBarMessage(
        context,
        'A new verification code has been sent.',
        type: MessageType.success,
      );
    } catch (e) {
      if (mounted) LoadingWidgets.hideLoader(context);

      if (mounted) {
        HelperUtils.showSnackBarMessage(
          context,
          e.toString(),
          type: MessageType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    if (_otp.trim().length != 6 || _busy) {
      HelperUtils.showSnackBarMessage(
        context,
        'Please enter the 6-digit verification code.',
        type: MessageType.error,
      );
      return;
    }

    setState(() => _busy = true);
    LoadingWidgets.showLoader(context);

    try {
      String? firebaseIdToken;
      if (!_isEmail) {
        if (_verificationId == null || _verificationId!.isEmpty) {
          throw StateError('Request a new SMS verification code.');
        }
        final credential = await _repository.verifyOTP(
          otpVerificationId: _verificationId!,
          otp: _otp.trim(),
        );
        firebaseIdToken = await credential.user?.getIdToken(true);
        if (firebaseIdToken == null || firebaseIdToken.isEmpty) {
          throw StateError('Firebase verification failed.');
        }
      }
      final resetToken = await _repository.verifyPasswordResetOtp(
        type: widget.mode,
        otp: _otp.trim(),
        email: widget.email,
        phoneNumber: widget.phoneNumber,
        countryCode: widget.phoneCode,
        firebaseIdToken: firebaseIdToken,
      );

      if (!mounted) return;

      LoadingWidgets.hideLoader(context);

      Navigator.of(context).pushNamedAndRemoveUntil(
        Routes.resetPassword,
        (route) => false,
        arguments: {
          'mode': widget.mode,
          'email': widget.email,
          'phoneNumber': widget.phoneNumber,
          'phoneCode': widget.phoneCode,
          'regionCode': widget.regionCode,
          'resetToken': resetToken,
        },
      );
    } catch (e) {
      if (mounted) LoadingWidgets.hideLoader(context);

      if (mounted) {
        HelperUtils.showSnackBarMessage(
          context,
          e.toString(),
          type: MessageType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _timerText() {
    final minutes = _seconds ~/ 60;
    final seconds = _seconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.color.backgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconButton(
                padding: EdgeInsets.zero,
                alignment: Alignment.centerLeft,
                onPressed: () => Navigator.of(
                  context,
                ).pushNamedAndRemoveUntil(Routes.login, (route) => false),
                icon: Icon(
                  Icons.arrow_back_rounded,
                  color: context.color.textDefaultColor,
                ),
              ),
              const SizedBox(height: 28),
              CustomText(
                'Verify code',
                fontSize: context.font.extraLarge,
                fontWeight: FontWeight.w700,
              ),
              const SizedBox(height: 10),
              CustomText(
                _isEmail
                    ? 'Enter the 6-digit code sent to your email.'
                    : 'Enter the 6-digit code sent to your phone.',
                color: context.color.textLightColor,
              ),
              const SizedBox(height: 8),
              CustomText(
                _destination,
                fontWeight: FontWeight.w600,
                color: context.color.territoryColor,
              ),
              const SizedBox(height: 34),
              PinFieldAutoFill(
                codeLength: 6,
                currentCode: _otp,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: UnderlineDecoration(
                  textStyle: TextStyle(
                    fontSize: 20,
                    color: context.color.textDefaultColor,
                  ),
                  colorBuilder: FixedColorBuilder(context.color.territoryColor),
                ),
                onCodeChanged: (code) {
                  _otp = code ?? '';
                },
                onCodeSubmitted: (code) {
                  _otp = code;
                },
              ),
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerRight,
                child: _seconds == 0
                    ? TextButton(
                        onPressed: _resend,
                        child: const Text('Resend code'),
                      )
                    : CustomText(
                        'Resend code in ${_timerText()}',
                        color: context.color.textLightColor,
                      ),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _busy ? null : _verify,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Text('Verify'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
