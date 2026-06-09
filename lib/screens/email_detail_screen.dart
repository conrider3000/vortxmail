import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_widget_from_html/flutter_widget_from_html.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:ui' show ImageFilter;
import 'dart:convert';
import 'package:web/web.dart' as web;
import '../main.dart';
import '../models/account_model.dart';
import '../services/unified_email_service.dart';
import 'compose_screen.dart';
import 'main_drawer.dart';

class EmailDetailScreen extends StatefulWidget {
  final List<dynamic> messageList;
  final int initialIndex;
  final List<Account> accounts;
  final Function(dynamic msg, String property, dynamic value) onMessageUpdated;
  final Function(dynamic msg, String action) onMessageAction;

  const EmailDetailScreen({
    super.key,
    required this.messageList,
    required this.initialIndex,
    required this.accounts,
    required this.onMessageUpdated,
    required this.onMessageAction,
  });

  @override
  _EmailDetailScreenState createState() => _EmailDetailScreenState();
}

class _EmailDetailScreenState extends State<EmailDetailScreen> {
  final UnifiedEmailService _service = UnifiedEmailService();
  final FocusNode _focusNode = FocusNode();
  
  late int _currentIndex;
  late Account _currentAccount;

  late String _messageId;
  late String _emailSubject;
  late String _senderName;
  late String _senderEmail;
  late String _dateString;
  late bool _isStarred;

  late Future<Map<String, dynamic>> _detailFuture;
  String _threadId = "";

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _loadMessageData(_currentIndex, isInitial: true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _loadMessageData(int index, {bool isInitial = false}) {
    _currentIndex = index;
    final msg = widget.messageList[index];
    _messageId = msg['id'] ?? "";
    _emailSubject = msg['subject'] ?? 'Sem assunto';
    
    final fromMap = msg['from']?[0];
    _senderName = fromMap?['name'] ?? fromMap?['email'] ?? 'Sem Remetente';
    _senderEmail = fromMap?['email'] ?? '';
    _isStarred = msg['starred'] == true;
    _threadId = msg['thread_id'] ?? "";
    
    _dateString = _formatDate(msg['date']);

    _currentAccount = widget.accounts.firstWhere(
      (a) => a.grantId == msg['origin_grant_id'],
      orElse: () => Account(email: '', grantId: '', accessToken: ''),
    );

    final future = _service.fetchMessageDetails(_currentAccount, _messageId).then((data) {
      if (mounted && _messageId == (data['id'] ?? "")) {
        setState(() {
          _threadId = data['thread_id'] ?? "";
        });
      }
      return data;
    });

    if (isInitial) {
      _detailFuture = future;
    } else {
      setState(() {
        _detailFuture = future;
      });
    }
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

  Future<void> _toggleStarred() async {
    final currentMsg = widget.messageList[_currentIndex];
    setState(() {
      _isStarred = !_isStarred;
      currentMsg['starred'] = _isStarred;
    });

    widget.onMessageUpdated(currentMsg, 'starred', _isStarred);

    try {
      await _service.updateMessageStarredStatus(_currentAccount, _messageId, _isStarred);
    } catch (e) {
      print("Erro ao favoritar e-mail no detalhe: $e");
      setState(() {
        _isStarred = !_isStarred;
        currentMsg['starred'] = _isStarred;
      });
      widget.onMessageUpdated(currentMsg, 'starred', _isStarred);
    }
  }

  void _archiveMessage() {
    if (_threadId.isEmpty) return;
    final currentMsg = widget.messageList[_currentIndex];
    widget.onMessageAction(currentMsg, 'archive');
    _navigateToNextAfterAction();
  }

  void _deleteMessage() {
    if (_threadId.isEmpty) return;
    final currentMsg = widget.messageList[_currentIndex];
    widget.onMessageAction(currentMsg, 'delete');
    _navigateToNextAfterAction();
  }

  void _navigateToNextAfterAction() {
    widget.messageList.removeAt(_currentIndex);

    if (widget.messageList.isEmpty) {
      Navigator.pop(context);
      return;
    }

    if (_currentIndex >= widget.messageList.length) {
      _currentIndex = widget.messageList.length - 1;
    }

    _loadMessageData(_currentIndex);
  }

  Future<void> _markAsUnread() async {
    final currentMsg = widget.messageList[_currentIndex];
    try {
      await _service.updateMessageReadStatus(_currentAccount, _messageId, true);
      setState(() {
        currentMsg['unread'] = true;
      });
      widget.onMessageUpdated(currentMsg, 'unread', true);
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("E-mail marcado como não lido")),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Erro ao atualizar status: $e")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;
    final bool isWide = screenWidth > 800;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    final scaffold = Scaffold(
      backgroundColor: isDark ? const Color(0xFF1C1C1E) : const Color(0xFFF2F2F7),
      drawer: MainDrawer(
        selectedAccount: _currentAccount,
        onAccountSelected: (account) {
          Navigator.pop(context); // Fecha o drawer deslizante
          Navigator.pop(context, account); // Volta para inbox selecionando a conta
        },
      ),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF1C1C1E) : Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF007AFF)),
        leadingWidth: isWide ? 96 : null,
        leading: isWide
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Builder(
                    builder: (context) => IconButton(
                      icon: const Icon(Icons.menu_rounded),
                      onPressed: () => Scaffold.of(context).openDrawer(),
                      tooltip: "Abrir Menu",
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                      color: isDark ? Colors.amber : const Color(0xFF1C1C1E),
                    ),
                    onPressed: () {
                      final newMode = isDark ? ThemeMode.light : ThemeMode.dark;
                      VortxApp.themeNotifier.value = newMode;
                      SharedPreferences.getInstance().then((prefs) {
                        prefs.setBool('is_dark_mode', !isDark);
                      });
                    },
                  ),
                ],
              )
            : IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () {
                  Navigator.pop(context);
                },
              ),
        actions: [
          IconButton(
            icon: Icon(
              _isStarred ? Icons.star_rounded : Icons.star_outline_rounded,
              color: _isStarred ? const Color(0xFFFF9500) : (isDark ? Colors.white70 : const Color(0xFF8E8E93)),
            ),
            tooltip: _isStarred ? "Remover estrela" : "Adicionar estrela",
            onPressed: _toggleStarred,
          ),
          IconButton(
            icon: Icon(Icons.archive_rounded, color: isDark ? Colors.white70 : const Color(0xFF8E8E93)),
            tooltip: "Arquivar",
            onPressed: _archiveMessage,
          ),
          IconButton(
            icon: Icon(Icons.mark_as_unread_rounded, color: isDark ? Colors.white70 : const Color(0xFF8E8E93)),
            tooltip: "Marcar como não lido",
            onPressed: _markAsUnread,
          ),
          IconButton(
            icon: Icon(Icons.forward_rounded, color: isDark ? Colors.white70 : const Color(0xFF8E8E93)),
            tooltip: "Encaminhar",
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ComposeScreen(
                    accounts: [_currentAccount],
                    prefilledSubject: "Fwd: $_emailSubject",
                    prefilledBody: "\n\n---------- Encaminhado ----------\nDe: $_senderName <$_senderEmail>\nData: $_dateString\nAssunto: $_emailSubject\n\n",
                  ),
                ),
              );
            },
          ),
          IconButton(
            icon: Icon(Icons.delete_outline_rounded, color: isDark ? Colors.white70 : const Color(0xFF8E8E93)),
            tooltip: "Excluir",
            onPressed: _deleteMessage,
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
      body: SafeArea(
        child: Column(
          children: [
            if (isWide)
              Padding(
                padding: const EdgeInsets.only(left: 24.0, right: 24.0, top: 12.0, bottom: 0.0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                    label: const Text(
                      "Voltar para Entrada",
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF007AFF),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
              ),
            Expanded(
              child: FutureBuilder<Map<String, dynamic>>(
                future: _detailFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            "🌀",
                            style: TextStyle(fontSize: 48),
                          ),
                          const SizedBox(height: 24),
                          const CircularProgressIndicator(
                            color: Color(0xFF007AFF),
                            strokeWidth: 3,
                          ),
                          const SizedBox(height: 20),
                          Text(
                            "Carregando e-mail...",
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white70 : Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  if (snapshot.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Text(
                          "Erro ao carregar detalhes do e-mail:\n${snapshot.error}",
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.red, fontSize: 14),
                        ),
                      ),
                    );
                  }

            final data = snapshot.data!;
            final String body = data['body'] ?? data['snippet'] ?? 'Sem conteúdo';
            
            // Lógica de "Responder a Todos"
            final List<dynamic> toList = data['to'] ?? [];
            final List<dynamic> ccList = data['cc'] ?? [];
            // Remove o próprio usuário e o remetente da conta
            final allRecipients = [...toList, ...ccList].map((e) => e['email'] as String? ?? '').where((e) => e.isNotEmpty && e != _currentAccount.email && e != _senderEmail).toSet().toList();
            final bool showReplyAll = allRecipients.isNotEmpty;
            
            // Anexos
            final List<dynamic> attachments = data['attachments'] ?? [];

            final double horizontalPadding = isWide ? 80 : 48;
            final double availableHtmlWidth = screenWidth - horizontalPadding;
            final double tableWidth = availableHtmlWidth < 600 ? 600 : availableHtmlWidth;

            final emailContent = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _emailSubject,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.5,
                    color: isDark ? Colors.white : const Color(0xFF1C1C1E),
                  ),
                ),
                const SizedBox(height: 16),
                
                Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: const Color(0xFF007AFF).withOpacity(0.1),
                      child: Text(
                        _senderName.isNotEmpty ? _senderName[0].toUpperCase() : "U",
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF007AFF),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _senderName,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white : const Color(0xFF1C1C1E),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            "De: $_senderEmail",
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF8E8E93),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _dateString,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF8E8E93),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(Icons.chevron_left_rounded, size: 22),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          style: IconButton.styleFrom(
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          tooltip: "E-mail anterior",
                          onPressed: _currentIndex > 0
                              ? () => _loadMessageData(_currentIndex - 1)
                              : null,
                        ),
                        IconButton(
                          icon: const Icon(Icons.chevron_right_rounded, size: 22),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          style: IconButton.styleFrom(
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          tooltip: "Próximo e-mail",
                          onPressed: _currentIndex < widget.messageList.length - 1
                              ? () => _loadMessageData(_currentIndex + 1)
                              : null,
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Divider(color: isDark ? const Color(0xFF38383A) : const Color(0xFFE5E5EA), thickness: 0.8),
                const SizedBox(height: 16),
                
                if (attachments.isNotEmpty) ...[
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: attachments.map((att) {
                      final filename = att['filename'] ?? 'Anexo';
                      final sizeBytes = att['size'] ?? 0;
                      final sizeStr = sizeBytes > 1024 * 1024 ? '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB' : '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
                      return InkWell(
                        onTap: () async {
                          final attId = att['id'] as String?;
                          if (attId == null) return;
                          
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Baixando $filename...")));
                          
                          try {
                            final result = await _service.downloadAttachment(_currentAccount, _messageId, attId);
                            final base64String = result['dataBase64'];
                            final mimeType = result['contentType'] ?? 'application/octet-stream';
                            
                            if (kIsWeb && base64String != null) {
                              final dataUri = 'data:$mimeType;base64,$base64String';
                              final anchor = web.HTMLAnchorElement()
                                ..href = dataUri
                                ..download = filename
                                ..target = 'blank';
                              
                              web.document.body?.append(anchor);
                              anchor.click();
                              anchor.remove();
                              
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Download concluído!")));
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Download suportado apenas na versão web atualmente.")));
                            }
                          } catch (e) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Erro no download: $e")));
                          }
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            border: Border.all(color: isDark ? const Color(0xFF38383A) : const Color(0xFFE5E5EA)),
                            borderRadius: BorderRadius.circular(8),
                            color: isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.attachment_rounded, size: 20, color: Color(0xFF007AFF)),
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    filename.length > 20 ? '${filename.substring(0, 17)}...' : filename,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: isDark ? Colors.white : const Color(0xFF1C1C1E),
                                    ),
                                  ),
                                  Text(
                                    sizeStr,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF8E8E93),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 8),
                              const Icon(Icons.download_rounded, size: 18, color: Color(0xFF8E8E93)),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                ],
                
                // A área do e-mail em si deve ser renderizada como um papel em branco
                // para garantir que e-mails HTML complexos não fiquem ilegíveis no modo escuro.
                Container(
                  width: double.infinity,
                  color: Colors.white,
                  padding: const EdgeInsets.all(16),
                  child: body.toLowerCase().contains('<table')
                      ? SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: SizedBox(
                            width: tableWidth,
                            child: HtmlWidget(
                              body,
                              textStyle: const TextStyle(
                                fontSize: 15,
                                color: Colors.black87,
                                height: 1.4,
                              ),
                              customStylesBuilder: (element) {
                                if (element.localName == 'table') {
                                  return {'margin': '0 auto'};
                                }
                                return null;
                              },
                            ),
                          ),
                        )
                      : HtmlWidget(
                          body,
                          textStyle: const TextStyle(
                            fontSize: 15,
                            color: Colors.black87,
                            height: 1.4,
                          ),
                        ),
                ),
              ],
            );

            return Center(
              child: Container(
                width: double.infinity,
                margin: isWide ? const EdgeInsets.symmetric(vertical: 24, horizontal: 16) : EdgeInsets.zero,
                constraints: isWide ? const BoxConstraints(maxWidth: 1400) : null,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF2C2C2E) : Colors.white,
                  borderRadius: isWide ? BorderRadius.circular(16) : BorderRadius.zero,
                  boxShadow: isWide
                      ? [
                          BoxShadow(
                            color: Colors.black.withOpacity(isDark ? 0.3 : 0.06),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          )
                        ]
                      : null,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.symmetric(vertical: 24, horizontal: isWide ? 24 : 8),
                        child: emailContent,
                      ),
                    ),
                    
                    if (!isWide)
                      ClipRect(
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
                                Expanded(
                                  child: Container(
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    padding: const EdgeInsets.symmetric(horizontal: 12),
                                    alignment: Alignment.centerLeft,
                                    child: Row(
                                      children: [
                                        const Icon(Icons.search_rounded, color: Color(0xFF8E8E93), size: 20),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: TextField(
                                            readOnly: true,
                                            onTap: () {
                                              Navigator.pop(context);
                                            },
                                            decoration: const InputDecoration(
                                              hintText: "Buscar e-mails...",
                                              hintStyle: TextStyle(color: Color(0xFF8E8E93), fontSize: 15),
                                              border: InputBorder.none,
                                              isDense: true,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                IconButton(
                                  icon: const Icon(Icons.reply_rounded, color: Color(0xFF007AFF), size: 24),
                                  tooltip: "Responder",
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => ComposeScreen(
                                          accounts: [_currentAccount],
                                          prefilledTo: _senderEmail,
                                          prefilledSubject: _emailSubject.startsWith("Re: ")
                                              ? _emailSubject
                                              : "Re: $_emailSubject",
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    else
                      Container(
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1C1C1E) : const Color(0xFFF8F9FA),
                          borderRadius: const BorderRadius.only(
                            bottomLeft: Radius.circular(16),
                            bottomRight: Radius.circular(16),
                          ),
                          border: Border(
                            top: BorderSide(
                              color: isDark ? const Color(0xFF38383A) : const Color(0xFFE5E5EA), 
                              width: 0.8
                            ),
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.start,
                          children: [
                            ElevatedButton.icon(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ComposeScreen(
                                      accounts: [_currentAccount],
                                      prefilledTo: _senderEmail,
                                      prefilledSubject: _emailSubject.startsWith("Re: ")
                                          ? _emailSubject
                                          : "Re: $_emailSubject",
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.reply_rounded, color: Colors.white, size: 20),
                              label: const Text(
                                "Responder",
                                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF007AFF),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                            if (showReplyAll) ...[
                              const SizedBox(width: 12),
                              OutlinedButton.icon(
                                onPressed: () {
                                  final replyAllTo = [_senderEmail, ...allRecipients].join(', ');
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => ComposeScreen(
                                        accounts: [_currentAccount],
                                        prefilledTo: replyAllTo,
                                        prefilledSubject: _emailSubject.startsWith("Re: ")
                                            ? _emailSubject
                                            : "Re: $_emailSubject",
                                      ),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.reply_all_rounded, size: 20),
                                label: const Text(
                                  "Responder a todos",
                                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: isDark ? Colors.white : const Color(0xFF1C1C1E),
                                  side: BorderSide(color: isDark ? const Color(0xFF38383A) : const Color(0xFFE5E5EA)),
                                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ],
  ),
),
    );

    return KeyboardListener(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: (KeyEvent event) {
        if (event is KeyDownEvent) {
          if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
            if (_currentIndex > 0) {
              _loadMessageData(_currentIndex - 1);
            }
          } else if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
            if (_currentIndex < widget.messageList.length - 1) {
              _loadMessageData(_currentIndex + 1);
            }
          }
        }
      },
      child: scaffold,
    );
  }
}
