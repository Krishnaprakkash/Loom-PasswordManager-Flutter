import 'package:local_auth/local_auth.dart';
import '../crypto/secure_cache_service.dart';
import '../../features/vault/services/unlock_service.dart';

/// Unlocking with the phone's own lock (biometrics, PIN, pattern, password).
class DeviceAuthService {
  final _auth = LocalAuthentication();

  /// False when the device has no screen lock set up.
  Future<bool> isAvailable() => _auth.isDeviceSupported();

  Future<bool> authenticate() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Unlock Loom',
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      return false;
    }
  }

  /// Keeps the vault keys on the device only if a screen lock protects them.
  Future<void> cacheIfProtected(UnlockResult result) async {
    final cache = SecureCacheService();
    if (!await isAvailable()) {
      await cache.clearSession();
      return;
    }
    await cache.cacheSession(
      identityKeyPair: result.identityKeyPair,
      vaultKey: result.vaultKey,
      vaultId: result.vaultId,
    );
  }
}
