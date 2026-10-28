import 'dart:developer';

import 'package:eClassify/data/cubits/auth/authentication_cubit.dart';
import 'package:eClassify/data/repositories/auth_repository.dart';
import 'package:eClassify/utils/hive_utils.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// States for the login operation
abstract class LoginState {
  const LoginState();
}

/// Initial state when no login operation has been performed
class LoginInitial extends LoginState {
  const LoginInitial();
}

/// State indicating that the login operation is in progress
class LoginInProgress extends LoginState {
  const LoginInProgress();
}

class LogoutInProgress extends LoginState {}

/// State indicating successful login
class LoginSuccess extends LoginState {
  final bool isProfileCompleted;
  final dynamic credential;
  final Map<String, dynamic> apiResponse;

  const LoginSuccess({
    required this.isProfileCompleted,
    required this.credential,
    required this.apiResponse,
  });
}

class LogoutSuccess extends LoginState {}

/// State indicating failure in login
class LoginFailure extends LoginState {
  final dynamic errorMessage;

  const LoginFailure(this.errorMessage);
}

/// Cubit responsible for handling login operations
class LoginCubit extends Cubit<LoginState> {
  final AuthRepository _authRepository;
  final FirebaseAuth _firebaseAuth;
  final FirebaseMessaging _firebaseMessaging;

  /// Creates a new instance of [LoginCubit]
  LoginCubit()
    : _authRepository = AuthRepository(),
      _firebaseAuth = FirebaseAuth.instance,
      _firebaseMessaging = FirebaseMessaging.instance,
      super(const LoginInitial());

  /// Handles the login process
  Future<void> login({
    String? phoneNumber,
    required String firebaseUserId,
    required String type,
    required UserCredential credential,
    String? countryCode,
    String? regionCode,
    String? name,
    String? password,
  }) async {
    try {
      emit(const LoginInProgress());

      final token = await _getFCMToken();
      final user = await _getUpdatedUser(type, credential);
      final firebaseName = _getUserName(type, user, credential);

      final result = await _authRepository.numberLoginWithApi(
        phone: phoneNumber ?? credential.user!.providerData[0].phoneNumber,
        type: type,
        uid: firebaseUserId,
        fcmId: token,
        email: credential.user!.providerData[0].email,
        name: name ?? firebaseName,
        password: password,
        profile: credential.user!.providerData[0].photoURL,
        countryCode: countryCode,
        regionCode: regionCode,
      );

      await _handleLoginResponse(result, credential);
    } catch (e) {
      emit(LoginFailure(e));
    }
  }

  /// Handles login with Twilio
  Future<void> loginWithTwilio({
    required String phoneNumber,
    required String firebaseUserId,
    required String type,
    required Map<String, dynamic> credential,
    required String countryCode,
    required String regionCode,
  }) async {
    try {
      emit(const LoginInProgress());
      final token = await _getFCMToken();

      if (_isValidTwilioCredential(credential)) {
        await _handleTwilioLoginResponse(credential);
        return;
      }

      final result = await _authRepository.numberLoginWithApi(
        phone: phoneNumber,
        type: type,
        uid: firebaseUserId,
        fcmId: token,
        email: null,
        name: null,
        profile: null,
        countryCode: countryCode,
        regionCode: regionCode,
      );

      await _handleLoginResponse(result, credential);
    } catch (e) {
      emit(LoginFailure(e));
    }
  }

  /// Handles login with phone number and password
  Future<void> loginWithPhonePassword({
    required String phoneNumber,
    required String password,
    required String phoneCode,
    required String regionCode,
  }) async {
    try {
      emit(const LoginInProgress());
      final token = await _getFCMToken();

      final result = await _authRepository.loginWithPhonePassword(
        phoneNumber: phoneNumber,
        password: password,
        phoneCode: phoneCode,
        regionCode: regionCode,
        fcmId: token,
      );

      await _handleLoginResponse(result, {});
    } catch (e) {
      emit(LoginFailure(e));
    }
  }

  Future<void> loginWithEmailPassword({
    required String email,
    required String password,
  }) async {
    try {
      emit(const LoginInProgress());

      final token = await _getFCMToken();

      final result = await _authRepository.loginWithEmailPassword(
        email: email,
        password: password,
        fcmId: token,
      );

      await _handleLoginResponse(result, {});
    } catch (e) {
      final message = e.toString();

      // Existing email accounts that have never used the new password-reset
      // system may still only have Firebase credentials.
      if (message.contains('PASSWORD_NOT_SET_USE_FIREBASE') ||
          message.contains('User not found') ||
          message.contains('signup first')) {
        try {
          final credential = await _firebaseAuth.signInWithEmailAndPassword(
            email: email.trim(),
            password: password,
          );

          await credential.user!.reload();

          if (!(credential.user?.emailVerified ?? false)) {
            throw Exception('Please verify your email first.');
          }

          final syncedResult = await _authRepository.numberLoginWithApi(
            uid: credential.user!.uid,
            type: AuthenticationType.email.name,
            email: email.trim().toLowerCase(),
            password: password,
            name: _firebaseAuth.currentUser?.displayName,
            fcmId: await _getFCMToken(),
          );

          await _handleLoginResponse(syncedResult, {});
          return;
        } catch (firebaseError) {
          emit(LoginFailure(firebaseError));
          return;
        }
      }

      emit(LoginFailure(e));
    }
  }

  /// Gets FCM token with error handling
  Future<String?> _getFCMToken() async {
    try {
      return await _firebaseMessaging.getToken();
    } catch (_) {
      return '';
    }
  }

  /// Gets updated user information
  Future<User?> _getUpdatedUser(String type, UserCredential credential) async {
    if (type == AuthenticationType.apple.name) {
      final user = _firebaseAuth.currentUser;
      await credential.user!.reload();
      return user;
    }
    return null;
  }

  /// Gets user name based on authentication type
  String? _getUserName(
    String type,
    User? updatedUser,
    UserCredential credential,
  ) {
    if (type == AuthenticationType.apple.name) {
      return updatedUser?.displayName ??
          credential.user!.displayName ??
          credential.user!.providerData[0].displayName;
    }
    return credential.user!.providerData[0].displayName;
  }

  /// Handles login response
  Future<void> _handleLoginResponse(
    Map<String, dynamic> result,
    dynamic credential,
  ) async {
    HiveUtils.setJWT(result['token']);
    final data = result['data'];
    final isProfileCompleted = _isProfileCompleted(data);

    if (!isProfileCompleted) {
      HiveUtils.setProfileNotCompleted();
    }

    HiveUtils.setUserData(data);
    emit(
      LoginSuccess(
        apiResponse: Map<String, dynamic>.from(data),
        isProfileCompleted: isProfileCompleted,
        credential: credential,
      ),
    );
  }

  /// Handles Twilio login response
  Future<void> _handleTwilioLoginResponse(
    Map<String, dynamic> credential,
  ) async {
    HiveUtils.setJWT(credential['token']);
    final data = credential['data'];
    final isProfileCompleted = _isProfileCompleted(data);

    if (!isProfileCompleted) {
      HiveUtils.setProfileNotCompleted();
    }

    HiveUtils.setUserData(data);
    emit(
      LoginSuccess(
        apiResponse: Map<String, dynamic>.from(data),
        isProfileCompleted: isProfileCompleted,
        credential: credential,
      ),
    );
  }

  /// Checks if the profile is completed
  bool _isProfileCompleted(Map<String, dynamic> data) {
    return !(data['name'] == "" ||
        data['name'] == null ||
        data['email'] == "" ||
        data['email'] == null);
  }

  /// Validates Twilio credential format
  bool _isValidTwilioCredential(Map<String, dynamic> credential) {
    return credential.containsKey('token') && credential.containsKey('data');
  }

  Future<void> logoutUser() async {
    try {
      emit(LogoutInProgress());
      final fcm = await _getFCMToken();
      await _authRepository.logoutUser(fcmToken: fcm!);
      emit(LogoutSuccess());
    } on Exception catch (e, stack) {
      log(e.toString(), name: 'logoutUser');
      log('$stack', name: 'logoutUser');
      emit(LoginFailure(e.toString()));
    }
  }
}
