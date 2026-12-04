import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/app_config.dart';

class ApiService {
  static Future<Map<String, dynamic>> get(String action, [Map<String, String>? params]) async {
    final uri = Uri.parse(AppConfig.baseUrl).replace(queryParameters: {
      'action': action,
      ...?params,
    });
    final res = await http.get(uri);
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> post(String action, Map<String, dynamic> body) async {
    final uri = Uri.parse('${AppConfig.baseUrl}?action=$action');
    final res = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    return jsonDecode(res.body) as Map<String, dynamic>;
  }
}
