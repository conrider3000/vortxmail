import 'dart:convert';
import 'package:http/http.dart' as http;

class EmailService {
  // Substitua pelo seu Access Token da Nylas (ou o Grant ID)
  // Nota: Em produção, isso vem do seu StorageService que salvamos lá atrás.
  static const String baseUrl = 'https://api.us.nylas.com/v3';

  Future<List<dynamic>> fetchMessages(String grantId, String accessToken) async {
    final response = await http.get(
      Uri.parse('$baseUrl/grants/$grantId/messages'),
      headers: {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data['data']; // Lista de e-mails
    } else {
      throw Exception('Falha ao buscar e-mails: ${response.statusCode}');
    }
  }
}