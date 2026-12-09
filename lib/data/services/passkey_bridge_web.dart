import 'dart:js_interop';
import 'passkey_bridge.dart';

// Funções definidas em web/passkey.js (window.belaPasskey).
@JS('belaPasskey')
external _BelaPasskey? get _bela;

extension type _BelaPasskey._(JSObject _) implements JSObject {
  external JSPromise<JSBoolean> supported();
  external JSPromise<JSString> create(JSString optionsJson);
  external JSPromise<JSString> get(JSString optionsJson);
  external JSString? savedId();
  external JSString? savedEmail();
  external void save(JSString id, JSString email);
  external void clear();
  external JSBoolean neverAsk();
  external void setNeverAsk(JSBoolean v);
}

/// Versão do navegador: usa o navegador de verdade via web/passkey.js.
/// Se o script não estiver na página, tudo vira "indisponível".
class _WebBridge implements PasskeyBridge {
  @override
  Future<bool> isSupported() async {
    try {
      final b = _bela;
      if (b == null) return false;
      return (await b.supported().toDart).toDart;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String> create(String optionsJson) async =>
      (await _bela!.create(optionsJson.toJS).toDart).toDart;

  @override
  Future<String> get(String optionsJson) async =>
      (await _bela!.get(optionsJson.toJS).toDart).toDart;

  @override
  String? savedId() {
    try {
      final v = _bela?.savedId()?.toDart;
      return (v == null || v.isEmpty) ? null : v;
    } catch (_) {
      return null;
    }
  }

  @override
  String? savedEmail() {
    try {
      final v = _bela?.savedEmail()?.toDart;
      return (v == null || v.isEmpty) ? null : v;
    } catch (_) {
      return null;
    }
  }

  @override
  void save(String id, String email) {
    try {
      _bela?.save(id.toJS, email.toJS);
    } catch (_) {}
  }

  @override
  void clear() {
    try {
      _bela?.clear();
    } catch (_) {}
  }

  @override
  bool neverAsk() {
    try {
      return _bela?.neverAsk().toDart ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  void setNeverAsk(bool value) {
    try {
      _bela?.setNeverAsk(value.toJS);
    } catch (_) {}
  }
}

PasskeyBridge createBridge() => _WebBridge();
