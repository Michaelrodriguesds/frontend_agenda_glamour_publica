import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'biometric_reader.dart';

/// E-mail e senha guardados para o login com a digital.
class BiometricCredentials {
  final String email;
  final String password;
  const BiometricCredentials(this.email, this.password);
}

/// Login com a digital (opcional).
///
/// Como funciona: depois de um login normal (e-mail + senha) o app pergunta
/// se a pessoa quer entrar com a digital nas próximas vezes. Se aceitar, o
/// e-mail e a senha ficam no armazenamento seguro do aparelho (o mesmo do
/// token de login; no Android é protegido pelo Keystore). Ao tocar em
/// "Entrar com a digital", o app pede a digital e, só se der certo, usa esses
/// dados para fazer o login de sempre.
///
/// Tudo aqui é "à prova de falha": qualquer erro (aparelho sem digital,
/// plugin indisponível, navegador/web) vira "digital indisponível" e o app
/// segue funcionando exatamente como antes, só com e-mail e senha.
class BiometricService {
  BiometricService({BiometricReader? reader, FlutterSecureStorage? storage})
      : _reader = reader ?? createBiometricReader(),
        _storage = storage ?? const FlutterSecureStorage();

  static final BiometricService instance = BiometricService();

  static const _kEmail = 'bio_email';
  static const _kPass  = 'bio_pass';
  static const _kNever = 'bio_never_ask';

  final BiometricReader _reader;
  final FlutterSecureStorage _storage;

  /// Só no app Android (no navegador/PC o recurso não existe).
  static bool get supportedPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  // ── Dados do login recém-digitado (só em memória) ──────────────
  // A tela de login guarda aqui o que a pessoa digitou; depois que o login
  // dá certo, a tela principal consome (e apaga) para oferecer a digital.
  String? _pendingEmail;
  String? _pendingPass;

  void rememberPending(String email, String password) {
    if (!supportedPlatform) return;
    _pendingEmail = email;
    _pendingPass  = password;
  }

  BiometricCredentials? takePending() {
    final e = _pendingEmail, p = _pendingPass;
    clearPending();
    if (e == null || p == null) return null;
    return BiometricCredentials(e, p);
  }

  void clearPending() {
    _pendingEmail = null;
    _pendingPass  = null;
  }

  // ── Disponibilidade ────────────────────────────────────────────

  /// O aparelho tem leitor biométrico E pelo menos uma digital cadastrada?
  Future<bool> isAvailable() async {
    if (!supportedPlatform) return false;
    try {
      return await _reader.isSupported() && await _reader.hasEnrolled();
    } catch (_) {
      return false;
    }
  }

  /// Pede a digital. true = reconhecida; false = cancelou, errou, ficou
  /// bloqueada ou o aparelho não consegue.
  Future<bool> authenticate({
    String reason = 'Confirme sua digital para continuar',
  }) async {
    try {
      return await _reader.authenticate(reason);
    } catch (_) {
      return false;
    }
  }

  // ── Dados guardados ────────────────────────────────────────────

  Future<bool> isEnabled() async => (await storedEmail()) != null;

  Future<String?> storedEmail() async {
    try {
      final e = await _storage.read(key: _kEmail);
      final p = await _storage.read(key: _kPass);
      if (e == null || e.isEmpty || p == null || p.isEmpty) return null;
      return e;
    } catch (_) {
      return null; // ex.: backup restaurado sem a chave do Keystore
    }
  }

  Future<BiometricCredentials?> readCredentials() async {
    try {
      final e = await _storage.read(key: _kEmail);
      final p = await _storage.read(key: _kPass);
      if (e == null || e.isEmpty || p == null || p.isEmpty) return null;
      return BiometricCredentials(e, p);
    } catch (_) {
      return null;
    }
  }

  Future<void> enable(String email, String password) async {
    await _storage.write(key: _kEmail, value: email);
    await _storage.write(key: _kPass,  value: password);
    await setNeverAsk(false);
  }

  /// Desativa e apaga e-mail e senha guardados.
  Future<void> disable() async {
    try {
      await _storage.delete(key: _kEmail);
      await _storage.delete(key: _kPass);
    } catch (_) {}
  }

  /// "Não perguntar mais" no convite pós-login.
  Future<bool> neverAsk() async {
    try {
      return (await _storage.read(key: _kNever)) == '1';
    } catch (_) {
      return false;
    }
  }

  Future<void> setNeverAsk(bool value) async {
    try {
      if (value) {
        await _storage.write(key: _kNever, value: '1');
      } else {
        await _storage.delete(key: _kNever);
      }
    } catch (_) {}
  }
}
