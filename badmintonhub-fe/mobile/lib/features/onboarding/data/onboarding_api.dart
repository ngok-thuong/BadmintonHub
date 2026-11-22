import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/auth_api.dart' show toApiException;
import '../../auth/data/auth_providers.dart' show dioProvider;

/// Body of PUT /me/onboarding/profile (F01 UC-01-04).
class OnboardingProfile {
  const OnboardingProfile({this.fullName, this.selfAssessedRating, this.events = const [], this.handedness, this.areas = const [], this.timeSlots = const []});
  final String? fullName;

  /// null = "Bỏ qua": the server uses 1.200 and flags the profile for review (BR-01-18).
  final int? selfAssessedRating;
  final List<String> events;
  final String? handedness;
  final List<String> areas;
  final List<String> timeSlots;

  Map<String, dynamic> toJson() => {
    'full_name': ?fullName,
    'self_assessed_rating': selfAssessedRating,
    'events': events,
    'handedness': ?handedness,
    'areas': areas,
    'time_slots': timeSlots,
  };
}

/// Result we care about after saving step 2.
class OnboardingSaved {
  const OnboardingSaved({required this.rating, required this.tierName, this.fullName});
  final int rating;
  final String tierName;
  final String? fullName;
}

class OnboardingRepository {
  OnboardingRepository(this._dio);
  final Dio _dio;

  Future<OnboardingSaved> submitProfile(OnboardingProfile p) async {
    try {
      final r = await _dio.put<Map<String, dynamic>>('/me/onboarding/profile', data: p.toJson());
      final j = r.data ?? const {};
      final rating = (j['rating'] as Map?) ?? const {};
      return OnboardingSaved(
        rating: (rating['rating'] as num?)?.toInt() ?? (p.selfAssessedRating ?? 1200),
        tierName: rating['tier_name'] as String? ?? '',
        fullName: (j['profile'] as Map?)?['full_name'] as String?,
      );
    } catch (e) {
      throw toApiException(e);
    }
  }

  /// Step 3 choice, for the funnel only (`code|suggestion|create|skip`). Never blocks navigation.
  Future<void> complete(String clubChoice) async {
    try {
      await _dio.post<void>('/me/onboarding:complete', data: {'club_choice': clubChoice});
    } catch (e) {
      throw toApiException(e);
    }
  }
}

final onboardingRepositoryProvider = Provider<OnboardingRepository>((ref) => OnboardingRepository(ref.watch(dioProvider)));
