import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'biometric_reader.dart';

/// Versão para o app (Android): usa o plugin `local_auth`.
class _LocalAuthReader implements BiometricReader {
  final LocalAuthentication _auth = LocalAuthentication();

  @override
  Future<bool> isSupported() async {
    try {
      return await _auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> hasEnrolled() async {
    try {
      return (await _auth.getAvailableBiometrics()).isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          biometricOnly: true, // só digital/biometria (sem cair no PIN)
          stickyAuth:    true, // não cancela se o app for pro fundo por um instante
        ),
      );
    } on PlatformException catch (e) {
      debugPrint('BiometricReader: ${e.code}');
      return false;
    } catch (_) {
      return false;
    }
  }
}

BiometricReader createReader() => _LocalAuthReader();
