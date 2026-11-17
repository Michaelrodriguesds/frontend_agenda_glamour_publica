import 'package:dio/dio.dart';
import 'api_service.dart';
import '../../core/constants/api_endpoints.dart';
import '../models/announcement_model.dart';

/// Consulta pública (sem login) do aviso de manutenção/atualização.
class StatusService {
  final _api = ApiService();

  /// Devolve o aviso ativo, ou `null` se não houver.
  /// Em erro de rede lança exceção — quem chama mantém o que já mostrava.
  Future<Announcement?> getAnnouncement() async {
    final response = await _api.dio.get(
      ApiEndpoints.status,
      options: Options(
        sendTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
      ),
    );
    final data = response.data;
    final a = (data is Map) ? data['announcement'] : null;
    if (a is Map<String, dynamic>) {
      final ann = Announcement.fromJson(a);
      return ann.message.isEmpty ? null : ann;
    }
    return null;
  }
}
