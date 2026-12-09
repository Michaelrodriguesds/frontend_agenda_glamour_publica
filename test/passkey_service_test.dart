// Testes da lógica do login com a digital do navegador (passkey), sem navegador
// real: a ponte com o navegador e o servidor são trocados por versões de mentira.
// Rode com: flutter test test/passkey_service_test.dart
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:belaagenda/data/services/passkey_bridge.dart';
import 'package:belaagenda/data/services/passkey_service.dart';

class _FakeBridge implements PasskeyBridge {
  bool supported = true;
  Object? createError;
  Object? getError;
  String? id;
  String? email;
  bool never = false;
  String lastCreateOptions = '';
  String lastGetOptions = '';

  @override
  Future<bool> isSupported() async => supported;
  @override
  Future<String> create(String optionsJson) async {
    lastCreateOptions = optionsJson;
    if (createError != null) throw createError!;
    return jsonEncode({'id': 'CRED1', 'response': {'x': 1}});
  }

  @override
  Future<String> get(String optionsJson) async {
    lastGetOptions = optionsJson;
    if (getError != null) throw getError!;
    return jsonEncode({'id': 'CRED1', 'response': {'sig': 'abc'}});
  }

  @override
  String? savedId() => id;
  @override
  String? savedEmail() => email;
  @override
  void save(String i, String e) {
    id = i;
    email = e;
  }

  @override
  void clear() {
    id = null;
    email = null;
  }

  @override
  bool neverAsk() => never;
  @override
  void setNeverAsk(bool v) => never = v;
}

/// Servidor de mentira: responde conforme a rota.
class _FakeServer implements HttpClientAdapter {
  final List<RequestOptions> calls = [];
  int loginVerifyStatus = 200;
  bool optionsFail = false;
  bool verifyFail = false;

  @override
  void close({bool force = false}) {}

  ResponseBody _json(int status, Object body) => ResponseBody.fromString(
      jsonEncode(body), status,
      headers: {Headers.contentTypeHeader: ['application/json']});

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<List<int>>? requestStream, Future<void>? cancelFuture) async {
    calls.add(options);
    final p = options.path;
    if (p.endsWith('/passkey/register/options') || p.endsWith('/passkey/login/options')) {
      if (optionsFail) return _json(500, {'error': 'x'});
      return _json(200, {'options': {'challenge': 'ch'}, 'challengeToken': 'tok'});
    }
    if (p.endsWith('/passkey/register/verify')) {
      if (verifyFail) return _json(400, {'error': 'x'});
      return _json(200, {'ok': true, 'credentialId': 'CRED1'});
    }
    if (p.endsWith('/passkey/login/verify')) {
      if (loginVerifyStatus != 200) return _json(loginVerifyStatus, {'error': 'x'});
      return _json(200, {'token': 'JWT123', 'user': {}});
    }
    if (p.endsWith('/passkey/remove')) return _json(200, {'ok': true});
    return _json(404, {'error': 'rota'});
  }
}

void main() {
  late _FakeBridge bridge;
  late _FakeServer server;
  late String? savedToken;
  late PasskeyService svc;

  setUp(() {
    bridge = _FakeBridge();
    server = _FakeServer();
    savedToken = null;
    final dio = Dio()..httpClientAdapter = server;
    svc = PasskeyService(
      bridge: bridge,
      dio: dio,
      saveToken: (t) async => savedToken = t,
    );
  });

  group('disponibilidade', () {
    test('reflete o navegador', () async {
      expect(await svc.isSupported(), isTrue);
      bridge.supported = false;
      expect(await svc.isSupported(), isFalse);
    });

    test('erro na ponte vira "indisponível"', () async {
      final s = PasskeyService(bridge: _ThrowingBridge(), dio: Dio());
      expect(await s.isSupported(), isFalse);
    });

    test('ativada neste aparelho só depois de cadastrar', () async {
      expect(svc.isEnabledHere, isFalse);
      expect(await svc.enable('a@a.com'), isTrue);
      expect(svc.isEnabledHere, isTrue);
      expect(svc.savedEmail, 'a@a.com');
    });
  });

  group('ativar', () {
    test('fluxo completo: opções → digital → verificação → lembra o id', () async {
      expect(await svc.enable('a@a.com'), isTrue);
      expect(bridge.id, 'CRED1');
      expect(server.calls.map((c) => c.path.split('/api/auth/').last),
          ['passkey/register/options', 'passkey/register/verify']);
      final verify = server.calls.last.data as Map;
      expect(verify['challengeToken'], 'tok');
      expect((verify['response'] as Map)['id'], 'CRED1');
    });

    test('cancelar a digital = false e nada fica lembrado', () async {
      bridge.createError = Exception('NotAllowedError');
      expect(await svc.enable('a@a.com'), isFalse);
      expect(bridge.id, isNull);
    });

    test('servidor recusa = false e nada fica lembrado', () async {
      server.verifyFail = true;
      expect(await svc.enable('a@a.com'), isFalse);
      expect(bridge.id, isNull);
    });

    test('ativar limpa o "não perguntar mais"', () async {
      bridge.never = true;
      await svc.enable('a@a.com');
      expect(bridge.never, isFalse);
    });
  });

  group('entrar', () {
    test('sucesso salva o token e devolve ok', () async {
      bridge.id = 'CRED1';
      expect(await svc.login(), PasskeyLoginResult.ok);
      expect(savedToken, 'JWT123');
    });

    test('envia o id lembrado para restringir a digital', () async {
      bridge.id = 'CRED1';
      await svc.login();
      expect((server.calls.first.data as Map)['credentialId'], 'CRED1');
    });

    test('sem id lembrado não envia credentialId', () async {
      await svc.login();
      expect((server.calls.first.data as Map).containsKey('credentialId'), isFalse);
    });

    test('cancelou a digital = cancelled, sem token', () async {
      bridge.getError = Exception('NotAllowedError');
      expect(await svc.login(), PasskeyLoginResult.cancelled);
      expect(savedToken, isNull);
      expect(server.calls.length, 1); // só pediu as opções
    });

    test('servidor responde 401 = expired e o aparelho esquece a digital', () async {
      bridge.id = 'CRED1';
      bridge.email = 'a@a.com';
      server.loginVerifyStatus = 401;
      expect(await svc.login(), PasskeyLoginResult.expired);
      expect(bridge.id, isNull);
      expect(savedToken, isNull);
    });

    test('erro de servidor = failed, mantém a digital lembrada', () async {
      bridge.id = 'CRED1';
      server.loginVerifyStatus = 500;
      expect(await svc.login(), PasskeyLoginResult.failed);
      expect(bridge.id, 'CRED1');
    });

    test('falha ao pedir as opções = failed (nem chama a digital)', () async {
      server.optionsFail = true;
      expect(await svc.login(), PasskeyLoginResult.failed);
      expect(bridge.lastGetOptions, '');
    });
  });

  group('desativar', () {
    test('esquece neste aparelho e avisa o servidor', () async {
      bridge.id = 'CRED1';
      await svc.disable();
      expect(bridge.id, isNull);
      final call = server.calls.single;
      expect(call.path.endsWith('/passkey/remove'), isTrue);
      expect((call.data as Map)['credentialId'], 'CRED1');
    });

    test('mesmo sem rede esquece neste aparelho', () async {
      bridge.id = 'CRED1';
      server.loginVerifyStatus = 200;
      final s = PasskeyService(bridge: bridge, dio: Dio()..httpClientAdapter = _DeadServer());
      await s.disable();
      expect(bridge.id, isNull);
    });

    test('sem digital lembrada não chama o servidor', () async {
      await svc.disable();
      expect(server.calls, isEmpty);
    });
  });

  group('login digitado em memória', () {
    test('é entregue uma única vez', () {
      svc.markJustTyped('a@a.com');
      expect(svc.takeJustTyped(), 'a@a.com');
      expect(svc.takeJustTyped(), isNull);
    });

    test('clearJustTyped descarta', () {
      svc.markJustTyped('a@a.com');
      svc.clearJustTyped();
      expect(svc.takeJustTyped(), isNull);
    });
  });
}

class _ThrowingBridge extends _FakeBridge {
  @override
  Future<bool> isSupported() async => throw StateError('boom');
}

class _DeadServer implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<List<int>>? requestStream, Future<void>? cancelFuture) async =>
      throw DioException(requestOptions: options, type: DioExceptionType.connectionError);
}
