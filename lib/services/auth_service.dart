import 'dart:convert';
import 'package:http/http.dart' as http;

class AuthService {
  // Agora esta função retorna um Map com os dados da Nylas
  Future<Map<String, dynamic>> exchangeCodeForGrant(String code) async {
    final url = Uri.parse('https://us-central1-vortex-a561c.cloudfunctions.net/exchangeCodeForGrant');

    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'code': code}),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body); // Retorna o grant_id e o email se a Nylas enviar
    } else {
      throw Exception('Erro na API: ${response.body}');
    }
  }
}