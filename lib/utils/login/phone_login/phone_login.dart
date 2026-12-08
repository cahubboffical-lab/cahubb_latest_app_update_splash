import 'dart:io';

import 'package:eClassify/utils/api.dart';
import 'package:eClassify/utils/constant.dart';
import 'package:eClassify/utils/login/lib/login_status.dart';
import 'package:eClassify/utils/login/lib/login_system.dart';
import 'package:eClassify/utils/login/lib/payloads.dart';
import 'package:firebase_auth/firebase_auth.dart';

class PhoneLogin extends LoginSystem {
  String? verificationId;
  String? phoneNumber;
  int? _resendingToken;
  String? _verificationPhoneNumber;

  @override
  Future<UserCredential?> login() async {
    try {
      emit(MProgress());

      final phonePayload = payload as PhoneLoginPayload;

      // OTP-based login
      PhoneAuthCredential credential = PhoneAuthProvider.credential(
        verificationId: verificationId ?? "",
        smsCode: phonePayload.getOTP()!,
      );

      UserCredential userCredential = await firebaseAuth.signInWithCredential(
        credential,
      );

      emit(MSuccess());

      return userCredential;
    } catch (e) {
      emit(MFail(e));
    }
    return null;
  }

  @override
  Future<void> requestVerification() async {
    emit(MOtpSendInProgress());

    if (Constant.otpServiceProvider == 'twilio') {
      try {
        await getTwilioOtp();
        super.requestVerification();
      } on ApiException catch (e) {
        emit(MFail(e.errorMessage));
      } catch (e) {
        emit(MFail(e.toString()));
      }
      return;
    }

    final phonePayload = payload as PhoneLoginPayload;
    final normalizedPhoneCode = phonePayload.phoneCode
        .replaceAll('+', '')
        .trim();
    final normalizedPhoneNumber = phonePayload.phoneNumber
        .replaceAll(RegExp(r'[^0-9]'), '')
        .trim();

    final requestedPhoneNumber = "+$normalizedPhoneCode$normalizedPhoneNumber";
    if (_verificationPhoneNumber != requestedPhoneNumber) {
      _verificationPhoneNumber = requestedPhoneNumber;
      verificationId = null;
      _resendingToken = null;
    }

    await FirebaseAuth.instance
        .verifyPhoneNumber(
          timeout: Duration(seconds: Constant.otpTimeOutSecond),
          phoneNumber: requestedPhoneNumber,
          verificationCompleted: (PhoneAuthCredential credential) {},
          verificationFailed: (FirebaseAuthException e) {
            // A stale resend/reCAPTCHA session must not leak into the next try.
            _resendingToken = null;
            emit(MFail(e));
          },
          codeSent: (String verificationId, int? resendToken) {
            super.requestVerification();
            _resendingToken = resendToken;
            this.verificationId = verificationId;
          },
          codeAutoRetrievalTimeout: (String verificationId) {},
          // Firebase resend tokens are Android-only. Supplying stale state to
          // the iOS reCAPTCHA flow can invalidate a subsequent attempt.
          forceResendingToken: Platform.isAndroid ? _resendingToken : null,
        )
        .then((value) {});
  }

  Future<Map<String, dynamic>> getTwilioOtp() async {
    final phonePayload = payload as PhoneLoginPayload;

    final normalizedCode = phonePayload.phoneCode
        .replaceAll(RegExp(r'[^0-9]'), '')
        .trim();

    final normalizedNumber = phonePayload.phoneNumber
        .replaceAll(RegExp(r'[^0-9]'), '')
        .trim();

    phoneNumber = '+$normalizedCode$normalizedNumber';

    final parameters = {
      'number': normalizedNumber,
      'country_code': normalizedCode,
    };

    return await Api.get(url: Api.getTwilioOtp, queryParameters: parameters);
  }

  @override
  void onEvent(MLoginState state) {}
}
