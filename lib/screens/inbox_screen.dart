import 'dart:async';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:web/web.dart' as web;
import 'package:shared_preferences/shared_preferences.dart';
import '../main.dart';
import '../services/unified_email_service.dart';
import '../services/storage_service.dart';
import '../models/account_model.dart';
import 'main_drawer.dart';
import 'email_detail_screen.dart';
import 'compose_screen.dart';

class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key});

  @override
  _InboxScreenState createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  final UnifiedEmailService _service = UnifiedEmailService();
  final StorageService _storage = StorageService();
  
  late Future<List<dynamic>> _inboxFuture;
  List<Account> _accounts = [];
  List<dynamic> _cachedMessages = []; // Cache local para buscas e exclusões
  Map<String, dynamic>? _lastAction; // Guarda a última exclusão/arquivamento para desfazer
  
  Account? _selectedAccount;
  String _searchQuery = "";
  String _currentFilter = 'in:inbox'; // Filtro ativo
  final TextEditingController _searchController = TextEditingController();
  bool _showUpdateAvailableBanner = false;

  // Paginação e busca via servidor
  int _currentPage = 1;
  Map<String, String?> _nextPageTokens = {};
  List<Map<String, String?>> _pageTokensHistory = [{}]; // Página 1 começa sem token
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _loadAccountsAndInbox();
    _setupUpdateListener();
  }

  void _setupUpdateListener() {
    if (kIsWeb) {
      Timer.periodic(const Duration(seconds: 15), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        try {
          final isUpdated = (web.window as dynamic).vortxMailUpdateAvailable;
          if (isUpdated == true) {
            timer.cancel();
            setState(() {
              _showUpdateAvailableBanner = true;
            });
          }
        } catch (e) {
          // fallback silencioso
        }
      });
    }
  }

  Widget _buildUpdateBanner() {
    return Container(
      color: const Color(0xFF007AFF), // Azul Apple
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          const Icon(Icons.system_update_rounded, color: Colors.white, size: 20),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              "Uma nova versão do VortxMail está disponível!",
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              if (kIsWeb) {
                web.window.location.reload();
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF007AFF),
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              minimumSize: Size.zero,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
            ),
            child: const Text(
              "Recarregar",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchDebounce?.cancel();
    if (_lastAction != null) {
      final Timer? timer = _lastAction!['timer'];
      timer?.cancel();
      final prevOwner = _lastAction!['ownerAccount'] as Account;
      final prevThread = _lastAction!['threadId'] as String;
      final prevType = _lastAction!['type'] as String;
      if (prevOwner.email.isNotEmpty && prevThread.isNotEmpty && prevType == 'delete') {
        _service.deleteThread(prevOwner, prevThread).catchError((e) => print("Erro ao deletar no dispose: $e"));
      }
    }
    super.dispose();
  }

  void _loadAccountsAndInbox() {
    _inboxFuture = _storage.getAccounts().then((accounts) {
      if (mounted) {
        setState(() {
          _accounts = accounts;
        });
      }
      return _fetchPage(accounts, pageNum: 1);
    });
  }

  Future<List<dynamic>> _fetchPage(List<Account> accounts, {required int pageNum}) async {
    if (accounts.isEmpty) return [];

    final tokens = _pageTokensHistory.length >= pageNum ? _pageTokensHistory[pageNum - 1] : <String, String?>{};
    
    // Constrói a busca combinando a pasta atual e o termo digitado
    String finalSearch = _currentFilter;
    if (_searchQuery.trim().isNotEmpty) {
      finalSearch = "$_currentFilter ${_searchQuery.trim()}";
    }

    final result = await _service.fetchAllMessages(
      accounts,
      pageTokens: tokens,
      searchQuery: finalSearch,
      limit: 15,
    );

    final messages = result['messages'] as List<dynamic>;
    final nextPageTokens = result['nextPageTokens'] as Map<String, String?>;

    if (mounted) {
      setState(() {
        _currentPage = pageNum;
        _nextPageTokens = nextPageTokens;
        
        if (_pageTokensHistory.length == pageNum) {
          _pageTokensHistory.add(nextPageTokens);
        } else if (_pageTokensHistory.length < pageNum) {
          while (_pageTokensHistory.length < pageNum) {
            _pageTokensHistory.add({});
          }
          _pageTokensHistory.add(nextPageTokens);
        }
        
        _cachedMessages = messages;
      });
    }
    return messages;
  }

  Future<void> _refreshInbox() async {
    setState(() {
      _currentPage = 1;
      _pageTokensHistory = [{}];
      _nextPageTokens = {};
      _inboxFuture = _fetchPage(_selectedAccount == null ? _accounts : [_selectedAccount!], pageNum: 1);
    });
    await _inboxFuture;
  }

  bool get _hasMorePages {
    if (_nextPageTokens.isEmpty) return false;
    return _nextPageTokens.values.any((token) => token != null && token.isNotEmpty);
  }

  void _goToNextPage() {
    if (!_hasMorePages) return;
    setState(() {
      _inboxFuture = _fetchPage(_selectedAccount == null ? _accounts : [_selectedAccount!], pageNum: _currentPage + 1);
    });
  }

  void _goToPreviousPage() {
    if (_currentPage <= 1) return;
    setState(() {
      _inboxFuture = _fetchPage(_selectedAccount == null ? _accounts : [_selectedAccount!], pageNum: _currentPage - 1);
    });
  }

  void _onSearchChanged(String query) {
    if (_searchDebounce?.isActive ?? false) _searchDebounce!.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 600), () {
      if (mounted) {
        setState(() {
          _searchQuery = query;
          _currentPage = 1;
          _pageTokensHistory = [{}];
          _nextPageTokens = {};
          _inboxFuture = _fetchPage(_selectedAccount == null ? _accounts : [_selectedAccount!], pageNum: 1);
        });
      }
    });
  }

  Widget _buildPaginationControls() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasMore = _hasMorePages;
    
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 16),
              onPressed: _currentPage > 1 ? _goToPreviousPage : null,
              tooltip: "Página anterior",
              constraints: const BoxConstraints(),
              padding: const EdgeInsets.all(8),
            ),
            const SizedBox(width: 12),
            Text(
              "Página $_currentPage",
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white70 : const Color(0xFF3A3A3C),
              ),
            ),
            const SizedBox(width: 12),
            IconButton(
              icon: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
              onPressed: hasMore ? _goToNextPage : null,
              tooltip: "Próxima página",
              constraints: const BoxConstraints(),
              padding: const EdgeInsets.all(8),
            ),
          ],
        ),
      ),
    );
  }

  void _triggerUndo() {
    if (_lastAction == null) return;
    final action = _lastAction!;
    
    final Timer? timer = action['timer'];
    timer?.cancel();
    
    setState(() {
      final int index = action['index'];
      final msg = action['msg'];
      if (index >= 0 && index <= _cachedMessages.length) {
        _cachedMessages.insert(index, msg);
      } else {
        _cachedMessages.add(msg);
      }
      _lastAction = null;
    });
  }

  void _deleteWithUndo(String messageId, String threadId, Account ownerAccount, dynamic msg) {
    if (_lastAction != null) {
      final Timer? prevTimer = _lastAction!['timer'];
      prevTimer?.cancel();
      final prevOwner = _lastAction!['ownerAccount'] as Account;
      final prevThread = _lastAction!['threadId'] as String;
      final prevType = _lastAction!['type'] as String;
      if (prevOwner.email.isNotEmpty && prevThread.isNotEmpty && prevType == 'delete') {
        _service.deleteThread(prevOwner, prevThread).catchError((e) => print("Erro ao excluir anterior: $e"));
      }
    }

    final int index = _cachedMessages.indexWhere((m) => m['id'] == messageId);
    if (index == -1) return;

    setState(() {
      _cachedMessages.removeAt(index);
    });

    final timer = Timer(const Duration(seconds: 5), () async {
      if (mounted) {
        if (_lastAction != null && _lastAction!['messageId'] == messageId) {
          setState(() {
            _lastAction = null;
          });
        }
      }
      if (ownerAccount.email.isNotEmpty && threadId.isNotEmpty) {
        try {
          await _service.deleteThread(ownerAccount, threadId);
        } catch (e) {
          print("Erro ao excluir thread: $e");
        }
      }
    });

    setState(() {
      _lastAction = {
        'type': 'delete',
        'messageId': messageId,
        'threadId': threadId,
        'ownerAccount': ownerAccount,
        'msg': msg,
        'index': index,
        'timer': timer,
      };
    });
  }

  void _archiveWithUndo(String messageId, String threadId, Account ownerAccount, dynamic msg) {
    if (_lastAction != null) {
      final Timer? prevTimer = _lastAction!['timer'];
      prevTimer?.cancel();
      final prevOwner = _lastAction!['ownerAccount'] as Account;
      final prevThread = _lastAction!['threadId'] as String;
      final prevType = _lastAction!['type'] as String;
      if (prevOwner.email.isNotEmpty && prevThread.isNotEmpty && prevType == 'delete') {
        _service.deleteThread(prevOwner, prevThread).catchError((e) => print("Erro ao excluir anterior: $e"));
      }
    }

    final int index = _cachedMessages.indexWhere((m) => m['id'] == messageId);
    if (index == -1) return;

    setState(() {
      _cachedMessages.removeAt(index);
    });

    final timer = Timer(const Duration(seconds: 5), () {
      if (mounted) {
        if (_lastAction != null && _lastAction!['messageId'] == messageId) {
          setState(() {
            _lastAction = null;
          });
        }
      }
    });

    setState(() {
      _lastAction = {
        'type': 'archive',
        'messageId': messageId,
        'threadId': threadId,
        'ownerAccount': ownerAccount,
        'msg': msg,
        'index': index,
        'timer': timer,
      };
    });
  }

  Future<void> _toggleTheme() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final newMode = isDark ? ThemeMode.light : ThemeMode.dark;
    VortxApp.themeNotifier.value = newMode;
    
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_dark_mode', !isDark);
  }

  Widget _buildThemeToggleButton() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Tooltip(
      message: isDark ? "Mudar para Modo Claro" : "Mudar para Modo Escuro",
      child: IconButton(
        icon: Icon(
          isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
          color: isDark ? Colors.amber : (isDark ? Colors.white : const Color(0xFF1C1C1E)),
        ),
        onPressed: _toggleTheme,
      ),
    );
  }

  String _formatDate(int timestamp) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
    final now = DateTime.now();
    
    if (date.day == now.day && date.month == now.month && date.year == now.year) {
      return "${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}";
    }
    
    final months = ["Jan", "Fev", "Mar", "Abr", "Mai", "Jun", "Jul", "Ago", "Set", "Out", "Nov", "Dez"];
    return "${date.day} ${months[date.month - 1]}";
  }

  Widget _buildSearchBar({bool isOpaque = false}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final Color bgColor = isOpaque
        ? (isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7))
        : (isDark ? const Color(0xFF1C1C1E).withOpacity(0.6) : const Color(0xFFE5E5EA).withOpacity(0.6));

    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          const Icon(Icons.search_rounded, color: Color(0xFF8E8E93), size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              style: TextStyle(
                fontSize: 15, 
                color: isDark ? Colors.white : const Color(0xFF1C1C1E),
              ),
              decoration: const InputDecoration(
                hintText: "Buscar e-mails...",
                hintStyle: TextStyle(color: Color(0xFF8E8E93), fontSize: 15),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          if (_searchQuery.isNotEmpty)
            GestureDetector(
              onTap: () {
                _searchController.clear();
                _searchDebounce?.cancel();
                setState(() {
                  _searchQuery = "";
                  _currentPage = 1;
                  _pageTokensHistory = [{}];
                  _nextPageTokens = {};
                  _inboxFuture = _fetchPage(_selectedAccount == null ? _accounts : [_selectedAccount!], pageNum: 1);
                });
              },
              child: const Icon(Icons.clear_rounded, color: Color(0xFF8E8E93), size: 18),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isMobile = MediaQuery.of(context).size.width < 600;

    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF1C1C1E) : Colors.white,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Color(0xFF007AFF)), // Azul Apple
        leadingWidth: isMobile ? null : 96,
        leading: isMobile
            ? null
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Builder(
                    builder: (context) => IconButton(
                      icon: const Icon(Icons.menu_rounded),
                      onPressed: () => Scaffold.of(context).openDrawer(),
                      tooltip: "Abrir Menu",
                    ),
                  ),
                  _buildThemeToggleButton(),
                ],
              ),
        title: Text(
          _selectedAccount == null ? "Caixa de Entrada" : _selectedAccount!.email,
          style: TextStyle(
            color: isDark ? Colors.white : const Color(0xFF1C1C1E),
            fontWeight: FontWeight.bold,
            letterSpacing: -0.5,
          ),
        ),
        actions: [
          if (isMobile)
            _buildThemeToggleButton(),
          // Exibe a barra de pesquisa na AppBar caso seja Desktop/Web
          if (!isMobile)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  if (_lastAction != null) ...[
                    TextButton.icon(
                      onPressed: _triggerUndo,
                      icon: const Icon(Icons.undo_rounded, size: 16),
                      label: Text(
                        _lastAction!['type'] == 'delete' ? "Desfazer Exclusão" : "Desfazer Arquivamento",
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: _lastAction!['type'] == 'delete' ? const Color(0xFFFF3B30) : const Color(0xFFFF9500),
                        backgroundColor: (_lastAction!['type'] == 'delete' ? const Color(0xFFFF3B30) : const Color(0xFFFF9500)).withOpacity(0.1),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  SizedBox(
                    width: 300,
                    child: _buildSearchBar(),
                  ),
                  const SizedBox(width: 8),
                  Tooltip(
                    message: "Escrever e-mail",
                    child: IconButton(
                      icon: const Icon(Icons.create_rounded, color: Color(0xFF007AFF)),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => ComposeScreen(accounts: _accounts)),
                        ).then((_) => _refreshInbox());
                      },
                    ),
                  ),
                ],
              ),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1, 
            color: isDark ? const Color(0xFF38383A) : const Color(0xFFE5E5EA), 
            thickness: 0.8
          ),
        ),
      ),
      drawer: MainDrawer(
        selectedAccount: _selectedAccount,
        currentFilter: _currentFilter,
        onFilterSelected: (filter) {
          setState(() {
            _currentFilter = filter;
            _currentPage = 1;
            _pageTokensHistory = [{}];
            _inboxFuture = _fetchPage(_selectedAccount == null ? _accounts : [_selectedAccount!], pageNum: 1);
          });
        },
        onAccountSelected: (account) {
          setState(() {
            _selectedAccount = account;
            _currentPage = 1;
            _pageTokensHistory = [{}];
            _inboxFuture = _fetchPage(_selectedAccount == null ? _accounts : [_selectedAccount!], pageNum: 1);
          });
        },
        onAccountsChanged: () {
          _storage.getAccounts().then((accounts) {
            if (mounted) {
              setState(() {
                _accounts = accounts;
              });
            }
          });
        },
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (_showUpdateAvailableBanner) _buildUpdateBanner(),

            Expanded(
              child: FutureBuilder<List<dynamic>>(
                    future: _inboxFuture,
                    builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting && _cachedMessages.isEmpty) {
            return const Center(child: CircularProgressIndicator(color: Color(0xFF007AFF)));
          }
          
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Text(
                  "Erro ao buscar e-mails:\n${snapshot.error}",
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.red, fontSize: 14),
                ),
              ),
            );
          }

          final messages = _cachedMessages;

          // Aplica o filtro de Conta e Pesquisa
          final filteredMessages = messages.where((msg) {
            if (_selectedAccount != null && msg['origin_grant_id'] != _selectedAccount!.grantId) {
              return false;
            }
            if (_searchQuery.isNotEmpty) {
              final subject = (msg['subject'] ?? '').toString().toLowerCase();
              final snippet = (msg['snippet'] ?? '').toString().toLowerCase();
              final sender = (msg['from']?[0]?['email'] ?? '').toString().toLowerCase();
              final query = _searchQuery.toLowerCase();
              return subject.contains(query) || snippet.contains(query) || sender.contains(query);
            }
            return true;
          }).toList();

          if (filteredMessages.isEmpty) {
            return Stack(
              children: [
                const Center(
                  child: Text(
                    "Nenhum e-mail encontrado",
                    style: TextStyle(color: Color(0xFF8E8E93), fontSize: 16),
                  ),
                ),
                // Permite pull-to-refresh mesmo quando vazio
                RefreshIndicator(
                  color: const Color(0xFF007AFF),
                  onRefresh: _refreshInbox,
                  child: ListView(children: const [SizedBox(height: 200)]),
                ),
                if (isMobile)
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: ClipRect(
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                        child: Container(
                          padding: const EdgeInsets.only(left: 16, right: 16, top: 12, bottom: 24),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1C1C1E).withOpacity(0.85) : Colors.white.withOpacity(0.85),
                            border: Border(
                              top: BorderSide(
                                color: isDark ? const Color(0xFF38383A) : const Color(0xFFE5E5EA), 
                                width: 0.8
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(child: _buildSearchBar(isOpaque: true)),
                              const SizedBox(width: 8),
                              _buildThemeToggleButton(),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          }

          final listContent = ListView.separated(
            padding: EdgeInsets.only(
              top: 12,
              left: 16,
              right: 16,
              bottom: isMobile ? 100 : 20, // Dá espaço para a barra de busca fixa e translúcida
            ),
            itemCount: filteredMessages.length + 1,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              if (index == filteredMessages.length) {
                return _buildPaginationControls();
              }
              final msg = filteredMessages[index];
              final String threadId = msg['thread_id'] ?? "";
              final String messageId = msg['id'] ?? "";
              final bool isUnread = msg['unread'] ?? false;
              
              // Dados do remetente
              final fromMap = msg['from']?[0];
              final String senderName = fromMap?['name'] ?? fromMap?['email'] ?? 'Sem Remetente';
              
              // Achar a conta correspondente
              final Account ownerAccount = _accounts.firstWhere(
                (a) => a.grantId == msg['origin_grant_id'],
                orElse: () => Account(email: '', grantId: '', accessToken: ''),
              );

              return Dismissible(
                key: Key(messageId),
                direction: DismissDirection.horizontal,
                background: Container(
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.only(left: 20),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF9500), // Laranja Apple (Arquivar)
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.archive_rounded, color: Colors.white, size: 28),
                ),
                secondaryBackground: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 20),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF3B30), // Vermelho Apple (Excluir)
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.delete_sweep_rounded, color: Colors.white, size: 28),
                ),
                onDismissed: (direction) {
                  if (direction == DismissDirection.startToEnd) {
                    _archiveWithUndo(messageId, threadId, ownerAccount, msg);
                  } else {
                    _deleteWithUndo(messageId, threadId, ownerAccount, msg);
                  }
                },
                child: GestureDetector(
                  onTap: () async {
                    if (ownerAccount.email.isNotEmpty) {
                      // Se está não lido, marca como lido silenciosamente
                      if (isUnread) {
                        try {
                          await _service.updateMessageReadStatus(ownerAccount, messageId, false);
                          setState(() {
                            msg['unread'] = false;
                          });
                        } catch (e) {
                          print("Erro ao marcar como lido: $e");
                        }
                      }
                      
                      final result = await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => EmailDetailScreen(
                            messageList: filteredMessages,
                            initialIndex: index,
                            accounts: _accounts,
                            onMessageUpdated: (updatedMsg, property, value) {
                              setState(() {
                                updatedMsg[property] = value;
                              });
                            },
                            onMessageAction: (actionMsg, action) {
                              final String targetMsgId = actionMsg['id'] ?? "";
                              final String targetThreadId = actionMsg['thread_id'] ?? "";
                              final Account targetAccount = _accounts.firstWhere(
                                (a) => a.grantId == actionMsg['origin_grant_id'],
                                orElse: () => Account(email: '', grantId: '', accessToken: ''),
                              );
                              
                              if (action == 'delete') {
                                _deleteWithUndo(targetMsgId, targetThreadId, targetAccount, actionMsg);
                              } else if (action == 'archive') {
                                _archiveWithUndo(targetMsgId, targetThreadId, targetAccount, actionMsg);
                              }
                            },
                          ),
                        ),
                      );

                      if (result is Account && mounted) {
                        setState(() {
                          _selectedAccount = result;
                          _currentPage = 1;
                          _pageTokensHistory = [{}];
                          _nextPageTokens = {};
                          _inboxFuture = _fetchPage(_selectedAccount == null ? _accounts : [_selectedAccount!], pageNum: 1);
                        });
                      }
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(isDark ? 0.3 : 0.02),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            // Emoji da Conta
                            if (_accounts.length > 1 && ownerAccount.emoji.isNotEmpty) ...[
                              Text(
                                ownerAccount.emoji,
                                style: const TextStyle(fontSize: 16),
                              ),
                              const SizedBox(width: 6),
                            ],
                            // Bolinha Azul Apple de E-mail não lido
                            if (isUnread) ...[
                              Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  color: Color(0xFF007AFF),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            
                            // Remetente
                            Expanded(
                              child: Text(
                                senderName,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: isUnread ? FontWeight.w700 : FontWeight.w600,
                                  color: isDark ? Colors.white : const Color(0xFF1C1C1E),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            
                            // Botão Estrela (Importante)
                            GestureDetector(
                              onTap: () async {
                                final bool currentStarred = msg['starred'] ?? false;
                                final bool newStarred = !currentStarred;
                                setState(() {
                                  msg['starred'] = newStarred;
                                });
                                try {
                                  await _service.updateMessageStarredStatus(ownerAccount, messageId, newStarred);
                                } catch (e) {
                                  print("Erro ao favoritar: $e");
                                  setState(() {
                                    msg['starred'] = currentStarred;
                                  });
                                }
                              },
                              child: MouseRegion(
                                cursor: SystemMouseCursors.click,
                                child: Icon(
                                  msg['starred'] == true ? Icons.star_rounded : Icons.star_outline_rounded,
                                  color: msg['starred'] == true ? const Color(0xFFFF9500) : const Color(0xFFC7C7CC),
                                  size: 20,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            
                            // Data
                            Text(
                              _formatDate(msg['date']),
                              style: const TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF8E8E93),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        
                        // Assunto
                        Text(
                          msg['subject'] ?? 'Sem assunto',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: isUnread ? FontWeight.w600 : FontWeight.w500,
                            color: isDark ? Colors.white70 : const Color(0xFF3A3A3C),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        
                        // Snippet/Corpo
                        Text(
                          msg['snippet'] ?? 'Sem conteúdo adicional',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF8E8E93),
                            height: 1.2,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        
                        // Badges da conta de origem no rodapé
                        if (_accounts.length > 1 && _selectedAccount == null) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: isDark 
                                  ? const Color(0xFF38383A) 
                                  : const Color(0xFFE5E5EA).withOpacity(0.5),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (ownerAccount.emoji.isNotEmpty) ...[
                                  Text(
                                    ownerAccount.emoji,
                                    style: const TextStyle(fontSize: 10),
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                Text(
                                  msg['origin_account'],
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: isDark ? Colors.white70 : const Color(0xFF8E8E93),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ]
                      ],
                    ),
                  ),
                ),
              );
            },
          );

          final listContentWrapped = Center(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: isMobile ? double.infinity : 800,
              ),
              child: listContent,
            ),
          );

          return Stack(
            children: [
              RefreshIndicator(
                color: const Color(0xFF007AFF),
                onRefresh: _refreshInbox,
                child: listContentWrapped,
              ),
              
              // Se for Mobile, exibe o botão desfazer flutuando logo acima da barra de busca inferior
              if (isMobile && _lastAction != null)
                Positioned(
                  bottom: 90, // Altura acima da barra inferior
                  left: 16,
                  right: 16,
                  child: Center(
                    child: Card(
                      color: isDark ? const Color(0xFF2C2C2E) : Colors.white,
                      elevation: 6,
                      shadowColor: Colors.black.withOpacity(0.3),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: Padding(
                        padding: const EdgeInsets.all(4.0),
                        child: TextButton.icon(
                          onPressed: _triggerUndo,
                          icon: const Icon(Icons.undo_rounded, size: 18),
                          label: Text(
                            _lastAction!['type'] == 'delete' ? "Desfazer Exclusão" : "Desfazer Arquivamento",
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: _lastAction!['type'] == 'delete' ? const Color(0xFFFF3B30) : const Color(0xFFFF9500),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

              // Se for Mobile, a barra de busca fica fixa na parte inferior com fundo translúcido (efeito blur)
              if (isMobile)
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: ClipRect(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Container(
                        padding: const EdgeInsets.only(left: 16, right: 16, top: 12, bottom: 24),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1C1C1E).withOpacity(0.85) : Colors.white.withOpacity(0.85),
                          border: Border(
                            top: BorderSide(
                              color: isDark ? const Color(0xFF38383A) : const Color(0xFFE5E5EA), 
                              width: 0.8
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(child: _buildSearchBar(isOpaque: true)),
                            const SizedBox(width: 8),
                            IconButton(
                              icon: const Icon(Icons.create_rounded, color: Color(0xFF007AFF), size: 24),
                              tooltip: "Escrever e-mail",
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => ComposeScreen(accounts: _accounts)),
                                ).then((_) => _refreshInbox());
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
        ),
      ],
    ),
  ),
  floatingActionButton: null,
);
  }
}