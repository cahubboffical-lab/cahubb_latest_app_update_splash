import 'package:eClassify/data/repositories/auth_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

abstract class ResetPasswordState {}

class ResetPasswordInitial extends ResetPasswordState {}

class ResetPasswordInProgress extends ResetPasswordState {}

class ResetPasswordSuccess extends ResetPasswordState {}

class ResetPasswordFailure extends ResetPasswordState {
  ResetPasswordFailure(this.errorMessage);

  final String errorMessage;
}

class ResetPasswordCubit extends Cubit<ResetPasswordState> {
  ResetPasswordCubit() : super(ResetPasswordInitial());

  final AuthRepository _authRepository = AuthRepository();

  Future<void> resetPassword({
    required String mode,
    required String resetToken,
    required String newPassword,
    String? email,
    String? phoneNumber,
    String? countryCode,
  }) async {
    try {
      emit(ResetPasswordInProgress());

      await _authRepository.completePasswordReset(
        type: mode,
        resetToken: resetToken,
        newPassword: newPassword,
        email: email,
        phoneNumber: phoneNumber,
        countryCode: countryCode,
      );

      emit(ResetPasswordSuccess());
    } catch (e) {
      emit(ResetPasswordFailure(e.toString()));
    }
  }
}
