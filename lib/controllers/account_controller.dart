import '../models/account_model.dart';
import '../services/auth_service.dart';
import '../services/storage_service.dart';

class AccountController {
  final AuthService _auth = AuthService();
  final StorageService _storage = StorageService();

  Future<Account> handleNewLogin(String code) async {
    // 1. Troca o código pelo Grant ID via seu Backend no Firebase
    final data = await _auth.exchangeCodeForGrant(code);
    
    // Pegamos os dados que a Nylas retorna
    final String grantId = data['grant_id']; 
    final String email = data['email'] ?? "usuario@email.com";
    final String? accessToken = data['access_token']; // Certifique-se de que sua API retorna isso

    // 2. Verifica se a conta já está cadastrada
    final existing = await _storage.getAccounts();
    final bool alreadyConnected = existing.any((a) => a.email.toLowerCase() == email.toLowerCase() || a.grantId == grantId);
    if (alreadyConnected) {
      throw Exception("Esta conta ($email) já está cadastrada no aplicativo.");
    }
    String chosenEmoji = '';

    final newAccount = Account(
      email: email, 
      grantId: grantId, 
      accessToken: accessToken ?? "",
      emoji: chosenEmoji,
    );

    // 3. Salva permanentemente no celular
    await _storage.saveAccount(newAccount);
    
    return newAccount;
  }
}