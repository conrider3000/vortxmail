import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:web/web.dart' as web;
import '../models/account_model.dart';
import '../services/storage_service.dart';
import '../controllers/account_controller.dart';
import 'nylas_login_screen.dart';
import 'login_screen.dart';
import '../services/unified_email_service.dart';

class MainDrawer extends StatefulWidget {
  final Account? selectedAccount;
  final ValueChanged<Account?>? onAccountSelected;
  final VoidCallback? onAccountsChanged;
  final String currentFilter;
  final ValueChanged<String>? onFilterSelected;

  const MainDrawer({
    super.key,
    this.selectedAccount,
    this.onAccountSelected,
    this.onAccountsChanged,
    this.currentFilter = 'in:inbox',
    this.onFilterSelected,
  });

  @override
  _MainDrawerState createState() => _MainDrawerState();
}

class _MainDrawerState extends State<MainDrawer> {
  final StorageService _storage = StorageService();
  final AccountController _accountController = AccountController();
  List<Account> _accounts = [];
  bool _showInstallButton = false;
  bool _showIosInstallHint = false;

  @override
  void initState() {
    super.initState();
    _loadAccounts();
    _checkInstallable();
  }

  void _checkInstallable() {
    if (kIsWeb) {
      try {
        final windowDyn = web.window as dynamic;
        final bool isInstalled = windowDyn.isPwaInstalled() == true;
        final bool hasPrompt = windowDyn.deferredInstallPrompt != null;
        
        final userAgent = web.window.navigator.userAgent.toLowerCase();
        final bool isIos = userAgent.contains('iphone') || userAgent.contains('ipad') || userAgent.contains('ipod');

        setState(() {
          _showInstallButton = !isInstalled && hasPrompt;
          _showIosInstallHint = isIos && !isInstalled;
        });

        windowDyn.onVortxMailInstallable = () {
          if (mounted) {
            setState(() {
              _showInstallButton = true;
            });
          }
        };

        windowDyn.onVortxMailInstalled = () {
          if (mounted) {
            setState(() {
              _showInstallButton = false;
            });
          }
        };
      } catch (e) {
        print("Erro ao verificar PWA: $e");
      }
    }
  }

  Future<void> _loadAccounts() async {
    final accounts = await _storage.getAccounts();
    setState(() => _accounts = accounts);
  }

  String _getProviderGroup(String email) {
    final emailLower = email.toLowerCase();
    if (emailLower.contains('gmail.com')) {
      return "Contas Google";
    } else if (emailLower.contains('outlook.com') ||
        emailLower.contains('hotmail.com') ||
        emailLower.contains('live.com') ||
        emailLower.contains('microsoft')) {
      return "Contas Microsoft";
    } else if (emailLower.contains('icloud.com') || emailLower.contains('apple')) {
      return "Contas Apple";
    } else {
      return "Outras Contas";
    }
  }

  void _showEmojiPicker(BuildContext context, Account account) {
    final List<String> emojis = [
      '✉️', '📧', '💼', '🏠', '🚀', '🎓', '💻', '💡', '🛡️', '🎨', 
      '🎵', '⚽', '🍕', '✈️', '🌟', '🔔', '❤️', '👤', '🏢', '🛠️', 
      '💰', '📈', '🛒', '🎁', '📅', '🔍', '⚙️', '🔑', '🌈', '🔥'
    ];
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF2C2C2E) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Escolha um emoji para esta conta",
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : const Color(0xFF1C1C1E),
                  ),
                ),
                const SizedBox(height: 16),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 6,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                  ),
                  itemCount: emojis.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return GestureDetector(
                        onTap: () async {
                          Navigator.pop(context);
                          await _updateAccountEmoji(account, "");
                        },
                        child: Container( 
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1C1C1E) : const Color(0xFFF2F2F7),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isDark ? const Color(0xFF38383A) : const Color(0xFFE5E5EA),
                              width: 1,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.email_outlined,
                            color: isDark ? Colors.white60 : const Color(0xFF8E8E93),
                            size: 20,
                          ),
                        ),
                      );
                    }
                    final emoji = emojis[index - 1];
                    return GestureDetector(
                      onTap: () async {
                        Navigator.pop(context);
                        await _updateAccountEmoji(account, emoji);
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1C1C1E) : const Color(0xFFF2F2F7),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          emoji,
                          style: const TextStyle(fontSize: 24),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _updateAccountEmoji(Account account, String emoji) async {
    final updatedAccounts = _accounts.map((a) {
      if (a.grantId == account.grantId) {
        return Account(
          email: a.email,
          grantId: a.grantId,
          accessToken: a.accessToken,
          emoji: emoji,
        );
      }
      return a;
    }).toList();

    await _storage.updateAccounts(updatedAccounts);
    setState(() {
      _accounts = updatedAccounts;
    });

    if (widget.onAccountsChanged != null) {
      widget.onAccountsChanged!();
    }

    if (widget.selectedAccount?.grantId == account.grantId) {
      final updatedSelected = updatedAccounts.firstWhere((a) => a.grantId == account.grantId);
      if (widget.onAccountSelected != null) {
        widget.onAccountSelected!(updatedSelected);
      }
    }
  }

  void _showSecurityDialog(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: isDark ? const Color(0xFF2C2C2E) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.security_rounded, color: Color(0xFF5856D6), size: 28),
              const SizedBox(width: 10),
              Text(
                "Segurança e Privacidade",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : const Color(0xFF1C1C1E),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSecurityPoint(
                  "🔑",
                  "Armazenamento 100% Local",
                  "Todas as suas credenciais, chaves de acesso (tokens) e e-mails baixados ficam gravados de forma segura e exclusiva no seu próprio dispositivo. Nós não temos servidores de banco de dados para salvar suas informações pessoais.",
                  isDark,
                ),
                const SizedBox(height: 16),
                _buildSecurityPoint(
                  "🌐",
                  "Conexão Direta com Provedores",
                  "A comunicação ocorre de forma direta entre o seu navegador/dispositivo e a API oficial do Nylas, que por sua vez se integra aos provedores de e-mail originais (Google, Microsoft, etc.). Sem intermediários lendo seus e-mails.",
                  isDark,
                ),
                const SizedBox(height: 16),
                _buildSecurityPoint(
                  "🚫",
                  "Sem Senhas Armazenadas",
                  "VortxMail não tem acesso à sua senha real. A autenticação utiliza o protocolo seguro OAuth (onde você faz login diretamente na tela do Google ou Microsoft e apenas nos concede uma autorização temporária de acesso).",
                  isDark,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(
                "Entendi",
                style: TextStyle(
                  color: Color(0xFF5856D6),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSecurityPoint(String emoji, String title, String description, bool isDark) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(emoji, style: const TextStyle(fontSize: 22)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: isDark ? Colors.white : const Color(0xFF1C1C1E),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: const TextStyle(
                  fontSize: 13,
                  color: Color(0xFF8E8E93),
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFilterItem({required IconData icon, required String title, required String filter, required bool isDark, required BuildContext context}) {
    final bool isSelected = widget.currentFilter == filter;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 2.0),
      child: ListTile(
        dense: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        tileColor: isSelected
            ? (isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7))
            : Colors.transparent,
        leading: Icon(icon, size: 20, color: isSelected ? const Color(0xFF007AFF) : null),
        title: Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
            color: isSelected ? const Color(0xFF007AFF) : null,
          ),
        ),
        onTap: () {
          if (widget.onFilterSelected != null) {
            widget.onFilterSelected!(filter);
          }
          Navigator.pop(context);
        },
      ),
    );
  }

  void _showIosInstallDialog(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: isDark ? const Color(0xFF2C2C2E) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Text("🌀", style: TextStyle(fontSize: 24)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  "Instalar VortxMail",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: isDark ? Colors.white : const Color(0xFF1C1C1E),
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Para instalar como app no seu iPhone/iPad:",
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white70 : const Color(0xFF3A3A3C),
                ),
              ),
              const SizedBox(height: 16),
              _buildIosStep("1", "Toque no botão de compartilhar", "⬆️", isDark),
              const SizedBox(height: 12),
              _buildIosStep("2", "Role e toque em \"Adicionar à Tela de Início\"", "➕", isDark),
              const SizedBox(height: 12),
              _buildIosStep("3", "Toque em \"Adicionar\"", "✅", isDark),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF007AFF).withOpacity(0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  "O app vai abrir em tela inteira, sem barra do navegador — igual a um app nativo!",
                  style: TextStyle(
                    fontSize: 13,
                    color: Color(0xFF007AFF),
                    fontWeight: FontWeight.w500,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(
                "Entendi",
                style: TextStyle(
                  color: Color(0xFF007AFF),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildIosStep(String number, String text, String emoji, bool isDark) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: const Color(0xFF007AFF).withOpacity(0.15),
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(
            number,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Color(0xFF007AFF),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 14,
              color: isDark ? Colors.white70 : const Color(0xFF3A3A3C),
              height: 1.3,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Text(emoji, style: const TextStyle(fontSize: 18)),
      ],
    );
  }

  void _showDisconnectConfirmDialog(BuildContext context, Account account) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: isDark ? const Color(0xFF2C2C2E) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            "Desconectar Conta",
            style: TextStyle(fontWeight: FontWeight.bold, color: isDark ? Colors.white : const Color(0xFF1C1C1E)),
          ),
          content: Text(
            "Tem certeza de que deseja desconectar a conta ${account.email}?\nTodos os e-mails associados a ela serão removidos da caixa de entrada.",
            style: TextStyle(color: isDark ? Colors.white70 : const Color(0xFF3A3A3C), fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancelar", style: TextStyle(color: Color(0xFF8E8E93))),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                await _disconnectAccount(account);
              },
              child: const Text(
                "Desconectar",
                style: TextStyle(color: Color(0xFFFF3B30), fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showRemoveAccountDialog(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: isDark ? const Color(0xFF2C2C2E) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            "Remover Conta",
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : const Color(0xFF1C1C1E),
            ),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: _accounts.length,
              itemBuilder: (context, index) {
                final account = _accounts[index];
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: (_accounts.length > 1 && account.emoji.isNotEmpty)
                      ? Text(
                          account.emoji,
                          style: const TextStyle(fontSize: 20),
                        )
                      : const Icon(Icons.email_outlined, color: Color(0xFF8E8E93)),
                  title: Text(
                    account.email,
                    style: TextStyle(
                      color: isDark ? Colors.white70 : const Color(0xFF1C1C1E),
                      fontSize: 14,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFFF3B30)),
                    onPressed: () {
                      Navigator.pop(context); // Fecha diálogo de remoção
                      _showDisconnectConfirmDialog(context, account);
                    },
                  ),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Voltar", style: TextStyle(color: Color(0xFF8E8E93))),
            ),
          ],
        );
      },
    );
  }

  Future<void> _disconnectAccount(Account account) async {
    // 1. Tenta revogar o Grant no Nylas para evitar cobranças futuras
    try {
      await UnifiedEmailService().deleteGrant(account.grantId);
    } catch (e) {
      print("Erro ao revogar Grant no Nylas (prosseguindo com exclusão local): $e");
    }

    // 2. Remove localmente
    final updatedAccounts = _accounts.where((a) => a.grantId != account.grantId).toList();
    await _storage.updateAccounts(updatedAccounts);
    
    setState(() {
      _accounts = updatedAccounts;
    });

    if (widget.onAccountsChanged != null) {
      widget.onAccountsChanged!();
    }

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Conta ${account.email} desconectada."),
          backgroundColor: const Color(0xFF1C1C1E),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }

    // Se a conta desconectada era a selecionada, limpa a seleção
    if (widget.selectedAccount?.grantId == account.grantId) {
      if (widget.onAccountSelected != null) {
        widget.onAccountSelected!(null);
      }
    }

    // Se não restou nenhuma conta, limpa tudo e recarrega ou navega para a tela de login
    if (updatedAccounts.isEmpty) {
      if (kIsWeb) {
        try {
          web.window.localStorage.clear();
          web.window.sessionStorage.clear();
        } catch (e) {
          print("Erro ao limpar localStorage: $e");
        }
        web.window.location.href = '/';
      } else {
        if (context.mounted) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const LoginScreen()),
            (route) => false,
          );
        }
      }
    }
  }

  Widget _buildAccountTile(BuildContext context, Account account, bool isDark) {
    final isSelected = widget.selectedAccount?.grantId == account.grantId;
    
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
      leading: _accounts.length > 1
          ? Tooltip(
              message: "Clique para alterar o emoji desta conta",
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: () => _showEmojiPicker(context, account),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: isSelected 
                          ? const Color(0xFF007AFF).withOpacity(0.1) 
                          : (isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE5E5EA).withOpacity(0.5)),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: account.emoji.isEmpty
                        ? Icon(
                            Icons.email_outlined,
                            color: isSelected ? const Color(0xFF007AFF) : (isDark ? Colors.white60 : const Color(0xFF8E8E93)),
                            size: 18,
                          )
                        : Text(
                            account.emoji,
                            style: const TextStyle(fontSize: 18),
                          ),
                  ),
                ),
              ),
            )
          : Icon(
              Icons.email_outlined,
              color: isSelected ? const Color(0xFF007AFF) : (isDark ? Colors.white60 : const Color(0xFF8E8E93)),
            ),
      title: Text(
        account.email,
        style: TextStyle(
          fontSize: 15,
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
          color: isSelected ? const Color(0xFF007AFF) : (isDark ? Colors.white70 : const Color(0xFF1C1C1E)),
        ),
      ),
      selected: isSelected,
      onTap: () {
        Navigator.pop(context);
        if (widget.onAccountSelected != null) {
          widget.onAccountSelected!(account);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final providers = _accounts.map((a) => _getProviderGroup(a.email)).toSet();
    final bool showHeaders = providers.length > 1;

    List<Widget> listItems = [];
    if (showHeaders) {
      final Map<String, List<Account>> grouped = {};
      for (final account in _accounts) {
        final provider = _getProviderGroup(account.email);
        grouped.putIfAbsent(provider, () => []).add(account);
      }
      
      grouped.forEach((provider, accounts) {
        listItems.add(
          Padding(
            padding: const EdgeInsets.only(left: 24, top: 16, bottom: 8),
            child: Text(
              provider.toUpperCase(),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white38 : Colors.black38,
                letterSpacing: 1.0,
              ),
            ),
          ),
        );
        for (final account in accounts) {
          listItems.add(_buildAccountTile(context, account, isDark));
        }
      });
    } else {
      for (final account in _accounts) {
        listItems.add(_buildAccountTile(context, account, isDark));
      }
    }

    if (_accounts.length > 1) {
      listItems.add(
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          child: Text(
            "Se quiser mudar o símbolo do seu e-mail, é só clicar no emoji dele.",
            style: TextStyle(
              fontSize: 12,
              fontStyle: FontStyle.italic,
              color: Color(0xFF8E8E93),
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Drawer(
      backgroundColor: isDark ? const Color(0xFF1C1C1E) : const Color(0xFFF8F9FA),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Cabeçalho Clean estilo Apple
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "🌀 VortxMail",
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                      color: isDark ? Colors.white : const Color(0xFF1C1C1E),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "${_accounts.length} ${_accounts.length == 1 ? 'conta conectada' : 'contas conectadas'}",
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF8E8E93),
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: isDark ? const Color(0xFF38383A) : const Color(0xFFE5E5EA), thickness: 0.8),
            const SizedBox(height: 12),
            
            // Opção "Todas as Caixas"
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              leading: Icon(
                Icons.all_inbox_rounded,
                color: widget.selectedAccount == null ? const Color(0xFF007AFF) : const Color(0xFF8E8E93),
              ),
              title: Text(
                "Todas as Caixas",
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: widget.selectedAccount == null ? FontWeight.w600 : FontWeight.w500,
                  color: widget.selectedAccount == null ? const Color(0xFF007AFF) : (isDark ? Colors.white70 : const Color(0xFF1C1C1E)),
                ),
              ),
              selected: widget.selectedAccount == null,
              onTap: () {
                Navigator.pop(context);
                if (widget.onAccountSelected != null) {
                  widget.onAccountSelected!(null);
                }
                if (widget.onFilterSelected != null) {
                  widget.onFilterSelected!('in:inbox'); // Garante que volte para a caixa de entrada
                }
              },
            ),

            // Opção "Não Lidos"
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              leading: Icon(
                Icons.mark_email_unread_rounded,
                color: widget.currentFilter == 'is:unread' ? const Color(0xFF007AFF) : const Color(0xFF8E8E93),
              ),
              title: Text(
                "Não Lidos",
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: widget.currentFilter == 'is:unread' ? FontWeight.w600 : FontWeight.w500,
                  color: widget.currentFilter == 'is:unread' ? const Color(0xFF007AFF) : (isDark ? Colors.white70 : const Color(0xFF1C1C1E)),
                ),
              ),
              selected: widget.currentFilter == 'is:unread',
              onTap: () {
                Navigator.pop(context);
                if (widget.onFilterSelected != null) {
                  widget.onFilterSelected!('is:unread');
                }
              },
            ),
            
            // Lista das contas individuais
            Expanded(
              child: ListView(
                children: [
                  ...listItems,
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0),
                    child: Text(
                      "PASTAS",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: isDark ? const Color(0xFFEBEBF5).withOpacity(0.6) : const Color(0xFF8E8E93),
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildFilterItem(
                    icon: Icons.send_rounded,
                    title: "Enviados",
                    filter: 'in:sent',
                    isDark: isDark,
                    context: context,
                  ),
                  _buildFilterItem(
                    icon: Icons.delete_outline_rounded,
                    title: "Lixeira",
                    filter: 'in:trash',
                    isDark: isDark,
                    context: context,
                  ),
                  _buildFilterItem(
                    icon: Icons.attachment_rounded,
                    title: "Com Anexos",
                    filter: 'has_attachment:true',
                    isDark: isDark,
                    context: context,
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
            
            Divider(height: 1, color: isDark ? const Color(0xFF38383A) : const Color(0xFFE5E5EA)),
            
            // Adicionar outra conta
            Padding(
              padding: const EdgeInsets.only(left: 16.0, right: 16.0, top: 16.0, bottom: 4.0),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                tileColor: isDark ? const Color(0xFF2C2C2E) : Colors.white,
                leading: const Icon(Icons.add_circle_outline_rounded, color: Color(0xFF007AFF)),
                title: const Text(
                  "Adicionar conta",
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF007AFF),
                  ),
                ),
                onTap: () async {
                  final String? code = await Navigator.push(
                    context, 
                    MaterialPageRoute(builder: (_) => const NylasLoginScreen())
                  );
                  
                  if (code != null) {
                    try {
                      await _accountController.handleNewLogin(code);
                      await _loadAccounts();
                      if (widget.onAccountsChanged != null) {
                        widget.onAccountsChanged!();
                      }
                    } catch (e) {
                      final cleanMessage = e.toString().replaceAll("Exception: ", "");
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(cleanMessage),
                          backgroundColor: const Color(0xFFFF3B30),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  }
                },
              ),
            ),

            // Remover conta
            Padding(
              padding: const EdgeInsets.only(
                left: 16.0,
                right: 16.0,
                top: 4.0,
                bottom: 4.0,
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                tileColor: isDark ? const Color(0xFF2C2C2E) : Colors.white,
                leading: const Icon(Icons.delete_outline_rounded, color: Color(0xFFFF3B30)),
                title: const Text(
                  "Remover conta",
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFFF3B30),
                  ),
                ),
                onTap: () => _showRemoveAccountDialog(context),
              ),
            ),

            // Segurança
            Padding(
              padding: EdgeInsets.only(
                left: 16.0,
                right: 16.0,
                top: 4.0,
                bottom: (_showInstallButton || _showIosInstallHint) ? 4.0 : 16.0,
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                tileColor: isDark ? const Color(0xFF2C2C2E) : Colors.white,
                leading: const Icon(Icons.security_rounded, color: Color(0xFF34C759)),
                title: const Text(
                  "Segurança",
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF34C759),
                  ),
                ),
                onTap: () => _showSecurityDialog(context),
              ),
            ),

            if (_showInstallButton)
              Padding(
                padding: EdgeInsets.only(left: 16.0, right: 16.0, top: 4.0, bottom: _showIosInstallHint ? 4.0 : 16.0),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  tileColor: isDark ? const Color(0xFF2C2C2E) : Colors.white,
                  leading: const Icon(Icons.download_for_offline_rounded, color: Color(0xFFAF52DE)),
                  title: const Text(
                    "Baixar webapp",
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFAF52DE),
                    ),
                  ),
                  onTap: () {
                    if (kIsWeb) {
                      (web.window as dynamic).triggerPwaInstall();
                    }
                  },
                ),
              ),
              
            if (_showIosInstallHint)
              Padding(
                padding: const EdgeInsets.only(left: 16.0, right: 16.0, top: 4.0, bottom: 16.0),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  tileColor: isDark ? const Color(0xFF2C2C2E) : Colors.white,
                  leading: const Icon(Icons.phone_iphone_rounded, color: Color(0xFF34C759)),
                  title: const Text(
                    "Instalar no iPhone/iPad",
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF34C759),
                    ),
                  ),
                  onTap: () => _showIosInstallDialog(context),
                ),
              ),
          ],
        ),
      ),
    );
  }
}