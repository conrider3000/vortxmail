import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:web/web.dart' as web;
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/inbox_screen.dart';
import 'screens/login_screen.dart';
import 'services/storage_service.dart';
import 'controllers/account_controller.dart';

void main() async {
  // Garante que o Flutter inicie antes de carregar o Storage
  WidgetsFlutterBinding.ensureInitialized();
  
  // Se houver um código de autenticação na URL (retorno do Nylas no Web)
  final uri = Uri.base;
  if (uri.queryParameters.containsKey('code')) {
    final code = uri.queryParameters['code'];
    
    // Limpa a URL no navegador imediatamente para evitar loops e destravar o botão
    if (kIsWeb) {
      try {
        web.window.history.replaceState(null, '', '/');
      } catch (e) {
        print("Erro ao limpar a URL: $e");
      }
    }

    if (code != null && code.isNotEmpty) {
      try {
        await AccountController().handleNewLogin(code);
      } catch (e) {
        print("Erro ao autenticar código na inicialização: $e");
      }
    }
  }
  
  // Verifica se o usuário já tem contas salvas
  final accounts = await StorageService().getAccounts();

  // Carrega a preferência de tema do usuário
  final prefs = await SharedPreferences.getInstance();
  final isDarkMode = prefs.getBool('is_dark_mode') ?? false;
  VortxApp.themeNotifier.value = isDarkMode ? ThemeMode.dark : ThemeMode.light;
  
  // Inicia o app, passando o resultado da verificação
  runApp(VortxApp(hasAccounts: accounts.isNotEmpty));
}

class VortxApp extends StatefulWidget {
  final bool hasAccounts;

  const VortxApp({super.key, required this.hasAccounts});

  static final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.light);

  @override
  State<VortxApp> createState() => _VortxAppState();
}

class _VortxAppState extends State<VortxApp> {
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: VortxApp.themeNotifier,
      builder: (_, ThemeMode currentMode, __) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'VortxMail',
          themeMode: currentMode,
          theme: ThemeData(
            brightness: Brightness.light,
            primaryColor: const Color(0xFF007AFF),
            scaffoldBackgroundColor: const Color(0xFFF2F2F7),
            cardColor: Colors.white,
            appBarTheme: const AppBarTheme(
              backgroundColor: Colors.white,
              foregroundColor: Color(0xFF1C1C1E),
            ),
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF007AFF),
              brightness: Brightness.light,
            ),
            useMaterial3: true,
          ),
          darkTheme: ThemeData(
            brightness: Brightness.dark,
            primaryColor: const Color(0xFF0A84FF),
            scaffoldBackgroundColor: const Color(0xFF1C1C1E),
            cardColor: const Color(0xFF2C2C2E),
            appBarTheme: const AppBarTheme(
              backgroundColor: Color(0xFF1C1C1E),
              foregroundColor: Colors.white,
            ),
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF0A84FF),
              brightness: Brightness.dark,
            ),
            useMaterial3: true,
          ),
          home: widget.hasAccounts ? const InboxScreen() : const LoginScreen(),
        );
      },
    );
  }
}