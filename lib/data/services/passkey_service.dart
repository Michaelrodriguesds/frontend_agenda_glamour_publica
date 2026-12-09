import 'dart:convert';
import 'package:dio/dio.dart';
import '../../core/constants/api_endpoints.dart';
import 'api_service.dart';
import 'passkey_bridge.dart';

/// Resultado de uma tentativa de entrar com a digital.
enum PasskeyLoginResult {
  ok,        // entrou (token já salvo)
  cancelled, // a pessoa cancelou ou não reconheceu a digital
  expired,   // o servidor não reconhece mais esta digital (precisa ativar de novo)
  failed,    // erro de rede/servidor
}

/// Login com a digital no navegador/app instalado (passkeys).
///
/// Nenhuma senha é guardada: o aparelho guarda uma chave protegida pela digital
/// e o servidor confere. Qualquer falha vira um resultado simples e o login
/// por e-mail e senha continua funcionando normalmente.
class PasskeyService {
  PasskeyService({PasskeyBridge? bridge, Dio? dio, Future<void> Function(String token)? saveToken})
      : _bridge = bridge ?? createPasskeyBridge(),
        _dio = dio,
        _saveToken = saveToken;

  static final PasskeyService instance = PasskeyService();

  final PasskeyBridge _bridge;
  final Dio? _dio;
  final Future<void> Function(String token)? _saveToken;

  Dio get _http => _dio ?? ApiService().dio;
  Future<void> _store(String token) async {
    final f = _saveToken;
    if (f != null) return f(token);
    final api = ApiService();
    await api.saveToken(token);
    await api.saveDisplayName(null); // igual ao login normal
  }

  // ── Login digitado recentemente (só em memória) ────────────────
  // A tela de login marca aqui; depois do login a tela principal oferece
  // ativar a digital (uma vez, não a cada abertura do app).
  String? _justTypedEmail;
  void markJustTyped(String email) => _justTypedEmail = email;
  void clearJustTyped() => _justTypedEmail = null;
  String? takeJustTyped() {
    final e = _justTypedEmail;
    _justTypedEmail = null;
    return e;
  }

  // ── Estado deste aparelho ──────────────────────────────────────
  Future<bool> isSupported() async {
    try {
      return await _bridge.isSupported();
    } catch (_) {
      return false;
    }
  }

  bool get isEnabledHere => _bridge.savedId() != null;
  String? get savedEmail => _bridge.savedEmail();
  bool get neverAsk => _bridge.neverAsk();
  void setNeverAsk(bool v) => _bridge.setNeverAsk(v);

  // ── Ativar (usuário já logado) ─────────────────────────────────
  /// Pede a digital ao aparelho e registra no servidor. true = ativado.
  Future<bool> enable(String email) async {
    try {
      final o = await _http.post(ApiEndpoints.passkeyRegisterOptions);
      final options = o.data['options'];
      final created = await _bridge.create(jsonEncode(options));
      final r = await _http.post(ApiEndpoints.passkeyRegisterVerify, data: {
        'response': jsonDecode(created),
        'challengeToken': o.data['challengeToken'],
      });
      final id = r.data['credentialId'];
      if (id is! String || id.isEmpty) return false;
      _bridge.save(id, email);
      _bridge.setNeverAsk(false);
      return true;
    } catch (_) {
      return false; // cancelou, aparelho recusou ou erro de rede
    }
  }

  // ── Entrar com a digital ───────────────────────────────────────
  Future<PasskeyLoginResult> login() async {
    final String options;
    final String challengeToken;
    try {
      final saved = _bridge.savedId();
      final o = await _http.post(ApiEndpoints.passkeyLoginOptions,
          data: {if (saved != null) 'credentialId': saved});
      options = jsonEncode(o.data['options']);
      challengeToken = o.data['challengeToken'] as String;
    } catch (_) {
      return PasskeyLoginResult.failed;
    }

    final String assertion;
    try {
      assertion = await _bridge.get(options);
    } catch (_) {
      return PasskeyLoginResult.cancelled;
    }

    try {
      final r = await _http.post(ApiEndpoints.passkeyLoginVerify, data: {
        'response': jsonDecode(assertion),
        'challengeToken': challengeToken,
      });
      final token = r.data['token'];
      if (token is! String || token.isEmpty) return PasskeyLoginResult.failed;
      await _store(token);
      return PasskeyLoginResult.ok;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        _bridge.clear(); // a digital deste aparelho não vale mais
        return PasskeyLoginResult.expired;
      }
      return PasskeyLoginResult.failed;
    } catch (_) {
      return PasskeyLoginResult.failed;
    }
  }

  // ── Desativar (usuário logado) ─────────────────────────────────
  /// Remove deste aparelho e do servidor. O aparelho é sempre esquecido, mesmo
  /// se o servidor não responder (a digital fica inútil sem o lembrete).
  Future<void> disable() async {
    final id = _bridge.savedId();
    _bridge.clear();
    if (id == null) return;
    try {
      await _http.post(ApiEndpoints.passkeyRemove, data: {'credentialId': id});
    } catch (_) {}
  }
}
