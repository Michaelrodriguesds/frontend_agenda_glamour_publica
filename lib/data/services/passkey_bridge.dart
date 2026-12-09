import 'passkey_bridge_stub.dart'
    if (dart.library.js_interop) 'passkey_bridge_web.dart' as impl;

/// Ponte para a digital do NAVEGADOR (WebAuthn). Só existe no site/app
/// instalado pelo navegador; no app Android e nos testes vira uma versão
/// "vazia" (digital indisponível), assim nada muda fora da web.
abstract class PasskeyBridge {
  /// O navegador/aparelho consegue usar digital?
  Future<bool> isSupported();

  /// Cadastro: recebe as opções (JSON) do servidor e devolve a resposta (JSON).
  /// Lança erro se a pessoa cancelar ou o aparelho recusar.
  Future<String> create(String optionsJson);

  /// Login: idem, para entrar.
  Future<String> get(String optionsJson);

  // O que este aparelho lembra (nada secreto).
  String? savedId();
  String? savedEmail();
  void save(String id, String email);
  void clear();
  bool neverAsk();
  void setNeverAsk(bool value);
}

PasskeyBridge createPasskeyBridge() => impl.createBridge();
