import '../models/email.dart';

class ApiService {
  Future<List<Email>> fetchEmailsFromAllAccounts(List<String> grants) async {
    List<Email> allEmails = [];
    
    // Logica de loop para buscar e-mails de cada grantId da Nylas
    for (var grantId in grants) {
      // Exemplo de preenchimento
      allEmails.add(Email(
        id: '1', 
        sender: 'servico@email.com', 
        subject: 'Conectado!', 
        snippet: 'Sua conta $grantId está ativa.'
      ));
    }
    return allEmails;
  }
}