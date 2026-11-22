import '../../auth/data/auth_api.dart' show toApiException;
import '../../auth/data/auth_models.dart';

export '../../auth/data/auth_models.dart' show ApiException;

/// Errors from the sessions / venues / invites repositories: the shared [ApiException] (`code`, Vietnamese
/// `message`, `details` — e.g. SESSION_FULL → `{capacity, waitlist_available}`).
typedef ApiError = ApiException;

extension ApiErrorX on ApiException {
  bool get isNetwork => code == 'NETWORK';
}

ApiError toApiError(Object e) => toApiException(e);

/// Wraps a Dio call so every failure surfaces as an [ApiError].
Future<T> guardApi<T>(Future<T> Function() call) async {
  try {
    return await call();
  } catch (e) {
    throw toApiError(e);
  }
}
