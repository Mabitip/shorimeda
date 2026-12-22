import '../core/network/api_client.dart';
import '../core/network/api_endpoints.dart';
import '../core/utils/json_helpers.dart';
import '../models/support_model.dart';

class SupportRepository {
  SupportRepository(this._api);

  final ApiClient _api;

  Future<SupportConfig> fetchSupportConfig() async {
    try {
      final res = await _api.get<Map<String, dynamic>>(
        ApiEndpoints.supportConfig,
        skipAuth: true,
      );
      return SupportConfig.fromJson(res.data ?? const {});
    } catch (_) {
      return const SupportConfig();
    }
  }

  Future<String?> submitTicket({
    required String category,
    required String subject,
    required String description,
    String? referenceId,
  }) async {
    final res = await _api.post<Map<String, dynamic>>(
      ApiEndpoints.supportTickets,
      data: {
        'category': category,
        'subject': subject.trim(),
        'description': description.trim(),
        if (referenceId != null && referenceId.trim().isNotEmpty)
          'referenceId': referenceId.trim(),
      },
    );
    final data = JsonHelpers.unwrapData(res.data);
    return data['message']?.toString() ??
        data['ticketId']?.toString();
  }
}
