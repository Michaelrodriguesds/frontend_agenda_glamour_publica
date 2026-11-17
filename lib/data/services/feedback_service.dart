import 'package:dio/dio.dart';
import 'api_service.dart';
import '../../core/constants/api_endpoints.dart';

/// Envia relatos (erro / melhoria) para o administrador.
class FeedbackService {
  final _api = ApiService();

  Future<void> send({required String type, required String message}) async {
    try {
      await _api.dio.post(ApiEndpoints.feedback, data: {
        'type': type,
        'message': message,
        'appVersion': ApiEndpoints.appVersion,
      });
    } on DioException catch (e) {
      throw _api.handleError(e);
    }
  }
}
