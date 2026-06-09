import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/account_model.dart';

class UnifiedEmailService {
  static const String baseUrl = 'https://api.us.nylas.com/v3';

  // Busca mensagens de TODAS as contas ao mesmo tempo (Paralelo)
  // Busca mensagens de TODAS as contas ao mesmo tempo (Paralelo)
  Future<Map<String, dynamic>> fetchAllMessages(
    List<Account> accounts, {
    Map<String, String?>? pageTokens,
    String? searchQuery,
    int limit = 15,
  }) async {
    List<dynamic> allMessages = [];
    Map<String, String?> nextPageTokens = {};
    
    // Dispara todas as requisições em paralelo
    final futures = accounts.map((account) async {
      if (account.accessToken.isEmpty) return null;
      
      try {
        final token = pageTokens?[account.grantId];
        final response = await http.post(
          Uri.parse('https://us-central1-vortex-a561c.cloudfunctions.net/fetchEmails'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'grantId': account.grantId,
            'accessToken': account.accessToken,
            'limit': limit,
            if (token != null && token.isNotEmpty) 'pageToken': token,
            if (searchQuery != null && searchQuery.isNotEmpty) 'q': searchQuery,
          }),
        );
        
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          final messages = data['data'] as List;
          final String? nextCursor = data['next_cursor'];
          
          final mapped = messages.map((m) => {
            ...m,
            'origin_account': account.email,
            'origin_grant_id': account.grantId
          }).toList();

          return {
            'grantId': account.grantId,
            'messages': mapped,
            'next_cursor': nextCursor,
          };
        } else {
          throw Exception("Erro ao buscar e-mails da conta: ${response.statusCode} - ${response.body}");
        }
      } catch (e) {
        print("Erro ao buscar e-mails da conta ${account.email}: $e");
        return null;
      }
    });

    final results = await Future.wait(futures);
    for (var res in results) {
      if (res != null) {
        allMessages.addAll(res['messages'] as List);
        nextPageTokens[res['grantId'] as String] = res['next_cursor'] as String?;
      }
    }

    // Ordena pelo timestamp
    allMessages.sort((a, b) => b['date'].compareTo(a['date']));
    return {
      'messages': allMessages,
      'nextPageTokens': nextPageTokens,
    };
  }

  // Cache de e-mails já abertos na sessão
  final Map<String, Map<String, dynamic>> _messageDetailsCache = {};

  // Busca o corpo completo (incluindo HTML) de um e-mail específico
  Future<Map<String, dynamic>> fetchMessageDetails(Account account, String messageId) async {
    if (_messageDetailsCache.containsKey(messageId)) {
      return _messageDetailsCache[messageId]!;
    }

    final response = await http.post(
      Uri.parse('https://us-central1-vortex-a561c.cloudfunctions.net/fetchMessageDetails'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'grantId': account.grantId,
        'accessToken': account.accessToken,
        'messageId': messageId,
      }),
    );

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body);
      final data = decoded['data'] as Map<String, dynamic>;
      _messageDetailsCache[messageId] = data; // Salva no cache local
      return data;
    } else {
      throw Exception("Erro ao buscar detalhes da mensagem: ${response.body}");
    }
  }

  // Baixa o binário de um anexo (base64) da nova Cloud Function
  Future<Map<String, dynamic>> downloadAttachment(Account account, String messageId, String attachmentId) async {
    final response = await http.post(
      Uri.parse('https://us-central1-vortex-a561c.cloudfunctions.net/downloadAttachment'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'grantId': account.grantId,
        'accessToken': account.accessToken,
        'messageId': messageId,
        'attachmentId': attachmentId,
      }),
    );

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body);
      if (decoded['success'] == true) {
        return {
          'base64Data': decoded['base64Data'],
          'contentType': decoded['contentType'],
        };
      }
      throw Exception("Falha ao baixar anexo: Sucesso falso");
    } else {
      throw Exception("Erro ao baixar anexo: ${response.body}");
    }
  }

  // Envia um novo e-mail
  Future<void> sendEmail(Account account, Map<String, dynamic> emailData) async {
    final response = await http.post(
      Uri.parse('https://us-central1-vortex-a561c.cloudfunctions.net/sendEmail'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'grantId': account.grantId,
        'accessToken': account.accessToken,
        'emailData': emailData,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception("Erro ao enviar e-mail: ${response.body}");
    }
  }

  // Atualiza o status de lido/não lido de um e-mail
  Future<void> updateMessageReadStatus(Account account, String messageId, bool unread) async {
    final response = await http.post(
      Uri.parse('https://us-central1-vortex-a561c.cloudfunctions.net/updateMessage'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'grantId': account.grantId,
        'accessToken': account.accessToken,
        'messageId': messageId,
        'updateData': {'unread': unread},
      }),
    );

    if (response.statusCode != 200) {
      throw Exception("Erro ao atualizar status do e-mail: ${response.body}");
    }
  }

  // Atualiza o status de favorito (estrela) de um e-mail
  Future<void> updateMessageStarredStatus(Account account, String messageId, bool starred) async {
    final response = await http.post(
      Uri.parse('https://us-central1-vortex-a561c.cloudfunctions.net/updateMessage'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'grantId': account.grantId,
        'accessToken': account.accessToken,
        'messageId': messageId,
        'updateData': {'starred': starred},
      }),
    );

    if (response.statusCode != 200) {
      throw Exception("Erro ao favoritar e-mail: ${response.body}");
    }
  }

  // Exclui/deleta um tópico inteiro de e-mail (thread)
  Future<void> deleteThread(Account account, String threadId) async {
    final response = await http.post(
      Uri.parse('https://us-central1-vortex-a561c.cloudfunctions.net/deleteThread'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'grantId': account.grantId,
        'accessToken': account.accessToken,
        'threadId': threadId,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception("Erro ao excluir tópico: ${response.body}");
    }
  }

  // Revoga/Deleta um grant (conexão da conta) no Nylas
  Future<void> deleteGrant(String grantId) async {
    final response = await http.post(
      Uri.parse('https://us-central1-vortex-a561c.cloudfunctions.net/deleteGrant'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'grantId': grantId,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception("Erro ao revogar conta no Nylas: ${response.body}");
    }
  }
}