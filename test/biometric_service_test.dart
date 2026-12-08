// Testes da lógica do login com a digital (sem aparelho real: o leitor de
// digital e o armazenamento seguro são trocados por versões de mentira).
// Rode com: flutter test test/biometric_service_test.dart
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:belaagenda/data/services/biometric_reader.dart';
import 'package:belaagenda/data/services/biometric_service.dart';

/// Leitor de digital de mentira.
class _FakeReader implements BiometricReader {
  bool supported = true;
  bool enrolled = true;
  bool authResult = true;
  Object? authError;
  Object? availabilityError;
  int authCalls = 0;

  @override
  Future<bool> isSupported() async {
    if (availabilityError != null) throw availabilityError!;
    return supported;
  }

  @override
  Future<bool> hasEnrolled() async => enrolled;

  @override
  Future<bool> authenticate(String reason) async {
    authCalls++;
    if (authError != null) throw authError!;
    return authResult;
  }
}

/// Armazenamento seguro de mentira (na memória).
class _MemStorage extends Fake implements FlutterSecureStorage {
  final Map<String, String> data = {};
  bool failing = false;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final key = invocation.namedArguments[#key] as String?;
    if (invocation.memberName == #read) {
      if (failing) return Future<String?>.error(PlatformException(code: 'keystore'));
      return Future<String?>.value(data[key]);
    }
    if (invocation.memberName == #write) {
      if (failing) return Future<void>.error(PlatformException(code: 'keystore'));
      data[key!] = invocation.namedArguments[#value] as String;
      return Future<void>.value();
    }
    if (invocation.memberName == #delete) {
      data.remove(key);
      return Future<void>.value();
    }
    return super.noSuchMethod(invocation);
  }
}

void main() {
  late _FakeReader auth;
  late _MemStorage storage;
  late BiometricService svc;

  setUp(() {
    // Nos testes o "aparelho" é um Android (é onde o recurso existe).
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    auth    = _FakeReader();
    storage = _MemStorage();
    svc     = BiometricService(reader: auth, storage: storage);
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  group('disponibilidade', () {
    test('aparelho com leitor e digital cadastrada = disponível', () async {
      expect(await svc.isAvailable(), isTrue);
    });

    test('aparelho sem suporte = indisponível', () async {
      auth.supported = false;
      expect(await svc.isAvailable(), isFalse);
    });

    test('leitor existe mas nenhuma digital cadastrada = indisponível', () async {
      auth.enrolled = false;
      expect(await svc.isAvailable(), isFalse);
    });

    test('erro do plugin vira "indisponível" (nunca quebra)', () async {
      auth.availabilityError = PlatformException(code: 'qualquer');
      expect(await svc.isAvailable(), isFalse);
    });

    test('fora do Android (ex.: iOS) = indisponível e não guarda login pendente', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        expect(BiometricService.supportedPlatform, isFalse);
        expect(await svc.isAvailable(), isFalse);
        svc.rememberPending('a@a.com', 'senha123');
        expect(svc.takePending(), isNull);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });

  group('pedir a digital', () {
    test('reconhecida = true', () async {
      expect(await svc.authenticate(), isTrue);
      expect(auth.authCalls, 1);
    });

    test('não reconhecida/cancelada = false', () async {
      auth.authResult = false;
      expect(await svc.authenticate(), isFalse);
    });

    test('erro do aparelho (bloqueada, sem digital...) = false, sem exceção', () async {
      auth.authError = PlatformException(code: 'LockedOut');
      expect(await svc.authenticate(), isFalse);
      auth.authError = StateError('algo inesperado');
      expect(await svc.authenticate(), isFalse);
    });
  });

  group('dados guardados', () {
    test('começa desativado', () async {
      expect(await svc.isEnabled(), isFalse);
      expect(await svc.storedEmail(), isNull);
      expect(await svc.readCredentials(), isNull);
    });

    test('ativar guarda e-mail e senha; desativar apaga os dois', () async {
      await svc.enable('ana@teste.com', 'senha123');
      expect(await svc.isEnabled(), isTrue);
      expect(await svc.storedEmail(), 'ana@teste.com');
      final c = await svc.readCredentials();
      expect(c!.email, 'ana@teste.com');
      expect(c.password, 'senha123');

      await svc.disable();
      expect(await svc.isEnabled(), isFalse);
      expect(await svc.readCredentials(), isNull);
      expect(storage.data.keys.where((k) => k.startsWith('bio_e') || k.startsWith('bio_p')), isEmpty);
    });

    test('só e-mail (sem senha) conta como desativado', () async {
      storage.data['bio_email'] = 'ana@teste.com';
      expect(await svc.isEnabled(), isFalse);
      expect(await svc.readCredentials(), isNull);
    });

    test('falha do armazenamento (ex.: backup sem a chave) = desativado, sem exceção', () async {
      await svc.enable('ana@teste.com', 'senha123');
      storage.failing = true;
      expect(await svc.isEnabled(), isFalse);
      expect(await svc.readCredentials(), isNull);
      expect(await svc.neverAsk(), isFalse);
    });

    test('"não perguntar mais" liga e desliga; ativar a digital limpa a marca', () async {
      expect(await svc.neverAsk(), isFalse);
      await svc.setNeverAsk(true);
      expect(await svc.neverAsk(), isTrue);
      await svc.setNeverAsk(false);
      expect(await svc.neverAsk(), isFalse);

      await svc.setNeverAsk(true);
      await svc.enable('ana@teste.com', 'senha123');
      expect(await svc.neverAsk(), isFalse);
    });
  });

  group('login digitado em memória', () {
    test('é entregue uma única vez e depois apagado', () {
      svc.rememberPending('ana@teste.com', 'senha123');
      final first = svc.takePending();
      expect(first!.email, 'ana@teste.com');
      expect(first.password, 'senha123');
      expect(svc.takePending(), isNull);
    });

    test('clearPending descarta', () {
      svc.rememberPending('ana@teste.com', 'senha123');
      svc.clearPending();
      expect(svc.takePending(), isNull);
    });

    test('sem nada digitado = nulo', () {
      expect(svc.takePending(), isNull);
    });
  });
}
