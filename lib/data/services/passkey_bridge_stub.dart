import 'passkey_bridge.dart';

/// Fora da web: digital do navegador indisponível.
class _NoBridge implements PasskeyBridge {
  @override
  Future<bool> isSupported() async => false;
  @override
  Future<String> create(String optionsJson) async => throw StateError('indisponivel');
  @override
  Future<String> get(String optionsJson) async => throw StateError('indisponivel');
  @override
  String? savedId() => null;
  @override
  String? savedEmail() => null;
  @override
  void save(String id, String email) {}
  @override
  void clear() {}
  @override
  bool neverAsk() => false;
  @override
  void setNeverAsk(bool value) {}
}

PasskeyBridge createBridge() => _NoBridge();
