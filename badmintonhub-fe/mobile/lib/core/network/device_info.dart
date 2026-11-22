import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

/// App version sent as `X-App-Version` (API-CONVENTIONS §1). Override with --dart-define=APP_VERSION=…
const appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '1.0.0');

String currentPlatform() {
  if (kIsWeb) return 'web';
  return switch (defaultTargetPlatform) {
    TargetPlatform.iOS || TargetPlatform.macOS => 'ios',
    _ => 'android',
  };
}

/// The installation id (generated once per install, BR-01-26) + what the backend wants to know about
/// this device. Sent with every login so sessions/push tokens are bound to the right installation.
class DeviceIdentity {
  DeviceIdentity({required this.installationId, required this.platform, this.pushToken});
  final String installationId;
  final String platform;
  String? pushToken;

  Map<String, dynamic> toJson() => {
    'installation_id': installationId,
    'platform': platform,
    'app_version': appVersion,
    'push_token': ?pushToken,
    'timezone': 'Asia/Ho_Chi_Minh',
    'locale': 'vi',
  };

  Map<String, String> get headers => {'X-Installation-Id': installationId, 'X-Platform': platform, 'X-App-Version': appVersion};
}

abstract class InstallationStore {
  Future<String?> read();
  Future<void> write(String id);
}

class SecureInstallationStore implements InstallationStore {
  SecureInstallationStore([FlutterSecureStorage? s]) : _s = s ?? const FlutterSecureStorage();
  final FlutterSecureStorage _s;
  static const _k = 'device.installation_id';

  @override
  Future<String?> read() => _s.read(key: _k);

  @override
  Future<void> write(String id) => _s.write(key: _k, value: id);
}

class MemoryInstallationStore implements InstallationStore {
  String? _id;
  @override
  Future<String?> read() async => _id;
  @override
  Future<void> write(String id) async => _id = id;
}

/// Loads (or creates on first launch) the installation id. Falls back to an in-memory id when secure
/// storage is unavailable so login still works (it just counts as a new device next launch).
Future<DeviceIdentity> loadDeviceIdentity(InstallationStore store) async {
  String? id;
  try {
    id = await store.read();
  } catch (_) {
    id = null;
  }
  if (id == null || id.isEmpty) {
    id = const Uuid().v4();
    try {
      await store.write(id);
    } catch (_) {}
  }
  return DeviceIdentity(installationId: id, platform: currentPlatform());
}
