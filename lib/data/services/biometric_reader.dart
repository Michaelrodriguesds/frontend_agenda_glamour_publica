import 'biometric_reader_stub.dart'
    if (dart.library.io) 'biometric_reader_io.dart' as impl;

/// Leitor de digital do aparelho.
///
/// Existe como interface por dois motivos: (1) o código do app (e os testes)
/// não dependem do plugin `local_auth`; (2) no site (web) o plugin nem é
/// incluído no build — a importação condicional abaixo escolhe uma versão
/// "vazia" que só diz "indisponível". Assim o login com a digital não pode
/// afetar o site publicado.
abstract class BiometricReader {
  /// O aparelho tem leitor biométrico?
  Future<bool> isSupported();

  /// Há pelo menos uma digital/biometria cadastrada?
  Future<bool> hasEnrolled();

  /// Pede a digital. true = reconhecida; false = cancelou, errou ou falhou.
  Future<bool> authenticate(String reason);
}

BiometricReader createBiometricReader() => impl.createReader();
