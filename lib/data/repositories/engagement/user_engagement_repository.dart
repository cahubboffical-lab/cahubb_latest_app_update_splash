import 'package:eClassify/utils/api.dart';

class UserEngagementRepository {
  const UserEngagementRepository();

  Future<void> track(String interestKey) async {
    try {
      await Api.post(
        url: 'user-engagement/opened',
        parameter: <String, dynamic>{'interest_key': interestKey},
      );
    } catch (_) {
      // Engagement tracking must never block the user's navigation.
    }
  }
}
