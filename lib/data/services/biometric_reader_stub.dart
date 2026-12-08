import 'biometric_reader.dart';

/// Versão para o site (web): digital indisponível.
class _NoReader implements BiometricReader {
  @override
  Future<bool> isSupported() async => false;

  @override
  Future<bool> hasEnrolled() async => false;

  @override
  Future<bool> authenticate(String reason) async => false;
}

BiometricReader createReader() => _NoReader();
