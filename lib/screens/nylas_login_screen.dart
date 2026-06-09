import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:web/web.dart' as web;
import 'package:url_launcher/url_launcher.dart';

class NylasLoginScreen extends StatefulWidget {
  const NylasLoginScreen({super.key});

  @override
  _NylasLoginScreenState createState() => _NylasLoginScreenState();
}

class _NylasLoginScreenState extends State<NylasLoginScreen> {
  // 1. COLE SEU CLIENT ID DA V2 AQUI:
  final String clientId = "fcb75eb4-9e58-4399-b1cc-270e5647cfcd"; 
  
  // 2. A URL EXATA COM O CALLBACK NO FINAL:
  final String redirectUri = "https://vortex-a561c.web.app/callback";

  @override
  void initState() {
    super.initState();
    _checkRedirectCode();
  }

  void _checkRedirectCode() {
    final uri = Uri.base;
    if (uri.queryParameters.containsKey('code')) {
      final code = uri.queryParameters['code'];
      
      Future.microtask(() {
        if (mounted) {
          Navigator.pop(context, code);
        }
      });
    }
  }

  Future<void> _startLogin() async {
    // Para a Nylas v3, usamos o endpoint correspondente à região (us no seu caso):
    final Uri url = Uri.parse(
      'https://api.us.nylas.com/v3/connect/auth?client_id=$clientId&redirect_uri=$redirectUri&response_type=code'
    );
    
    if (kIsWeb) {
      try {
        web.window.location.href = url.toString();
      } catch (e) {
        throw Exception('Não foi possível abrir o link de login: $e');
      }
    } else {
      if (!await launchUrl(url, mode: LaunchMode.platformDefault)) {
        throw Exception('Não foi possível abrir o link de login');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Conectar Conta"),
        centerTitle: true,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.mark_email_unread_outlined, size: 80, color: Colors.blueAccent),
            const SizedBox(height: 20),
            const Text(
              "VortxMail",
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            const Text(
              "Conecte sua conta de e-mail de forma segura.",
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 40),
            ElevatedButton.icon(
              onPressed: _startLogin,
              icon: const Icon(Icons.login),
              label: const Text("Conectar conta com Nylas"),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}