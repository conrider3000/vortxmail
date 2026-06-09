import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:convert';
import '../models/account_model.dart';
import '../services/unified_email_service.dart';

class ComposeScreen extends StatefulWidget {
  final List<Account> accounts;
  final String? prefilledTo;
  final String? prefilledSubject;
  final String? prefilledBody;

  const ComposeScreen({
    super.key,
    required this.accounts,
    this.prefilledTo,
    this.prefilledSubject,
    this.prefilledBody,
  });

  @override
  _ComposeScreenState createState() => _ComposeScreenState();
}

class _ComposeScreenState extends State<ComposeScreen> {
  final UnifiedEmailService _service = UnifiedEmailService();
  final _formKey = GlobalKey<FormState>();

  late Account _selectedAccount;
  final TextEditingController _toController = TextEditingController();
  final TextEditingController _subjectController = TextEditingController();
  final TextEditingController _bodyController = TextEditingController();

  List<PlatformFile> _attachments = [];
  bool _isSending = false;

  Future<void> _pickAttachments() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        withData: true, // Necessário para Web para pegar os bytes
      );

      if (result != null) {
        setState(() {
          for (var file in result.files) {
            // Limite de 3MB por arquivo para JSON payload
            if (file.size <= 3 * 1024 * 1024) {
              _attachments.add(file);
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text("O arquivo ${file.name} excede o limite de 3MB (MVP).")),
              );
            }
          }
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Erro ao selecionar arquivos: $e")),
      );
    }
  }

  void _removeAttachment(int index) {
    setState(() {
      _attachments.removeAt(index);
    });
  }

  @override
  void initState() {
    super.initState();
    // Seleciona a primeira conta por padrão
    _selectedAccount = widget.accounts.isNotEmpty
        ? widget.accounts.first
        : Account(email: '', grantId: '', accessToken: '');
    
    if (widget.prefilledTo != null) {
      _toController.text = widget.prefilledTo!;
    }
    if (widget.prefilledSubject != null) {
      _subjectController.text = widget.prefilledSubject!;
    }
    if (widget.prefilledBody != null) {
      _bodyController.text = widget.prefilledBody!;
    }
  }

  Future<void> _send() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedAccount.email.isEmpty) return;

    setState(() {
      _isSending = true;
    });

    List<Map<String, dynamic>> attachmentsJson = [];
    for (var file in _attachments) {
      if (file.bytes != null) {
        final base64Content = base64Encode(file.bytes!);
        attachmentsJson.add({
          "filename": file.name,
          "content_type": "application/octet-stream", // Tipo genérico
          "content": base64Content,
        });
      }
    }

    final emailData = {
      "to": [
        {"email": _toController.text.trim()}
      ],
      "subject": _subjectController.text.trim(),
      "body": _bodyController.text.trim(),
    };

    if (attachmentsJson.isNotEmpty) {
      emailData["attachments"] = attachmentsJson;
    }

    try {
      await _service.sendEmail(_selectedAccount, emailData);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("E-mail enviado com sucesso!")),
        );
        Navigator.pop(context); // Volta para a tela anterior
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Erro ao enviar e-mail: $e")),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color dividerColor = isDark ? const Color(0xFF38383A) : const Color(0xFFE5E5EA);
    final Color labelColor = isDark ? Colors.white60 : const Color(0xFF8E8E93);
    final Color textColor = isDark ? Colors.white : const Color(0xFF1C1C1E);

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF1C1C1E) : Colors.white,
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF1C1C1E) : Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF007AFF)), // Azul Apple
        title: Text(
          "Nova Mensagem",
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.bold,
            letterSpacing: -0.5,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.attach_file),
            tooltip: "Anexar arquivo (Máx 3MB)",
            onPressed: _pickAttachments,
          ),
          _isSending
              ? const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.0),
                  child: Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF007AFF)),
                      ),
                    ),
                  ),
                )
              : TextButton(
                  onPressed: _send,
                  child: const Text(
                    "Enviar",
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF007AFF),
                    ),
                  ),
                ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: dividerColor, thickness: 0.8),
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            children: [
              // Campo DE (Remetente)
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    "De:",
                    style: TextStyle(
                      fontSize: 16,
                      color: labelColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<Account>(
                        value: _selectedAccount,
                        isExpanded: true,
                        dropdownColor: isDark ? const Color(0xFF2C2C2E) : Colors.white,
                        style: TextStyle(
                          fontSize: 16,
                          color: textColor,
                          fontWeight: FontWeight.w500,
                        ),
                        items: widget.accounts.map((Account account) {
                          return DropdownMenuItem<Account>(
                            value: account,
                            child: Text(account.email),
                          );
                        }).toList(),
                        onChanged: (Account? newValue) {
                          if (newValue != null) {
                            setState(() {
                              _selectedAccount = newValue;
                            });
                          }
                        },
                      ),
                    ),
                  ),
                ],
              ),
              Divider(color: dividerColor, thickness: 0.8),
              
              // Campo PARA (Destinatário)
              TextFormField(
                controller: _toController,
                style: TextStyle(fontSize: 16, color: textColor),
                decoration: InputDecoration(
                  labelText: "Para:",
                  labelStyle: TextStyle(color: labelColor, fontWeight: FontWeight.w500),
                  border: InputBorder.none,
                  floatingLabelBehavior: FloatingLabelBehavior.never,
                  prefixText: "Para:   ",
                  prefixStyle: TextStyle(color: labelColor, fontSize: 16),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return "Informe o destinatário";
                  }
                  final emailRegex = RegExp(r'^[^@]+@[^@]+\.[^@]+$');
                  if (!emailRegex.hasMatch(value.trim())) {
                    return "Informe um e-mail válido";
                  }
                  return null;
                },
              ),
              Divider(color: dividerColor, thickness: 0.8),
              
              // Campo ASSUNTO
              TextFormField(
                controller: _subjectController,
                style: TextStyle(fontSize: 16, color: textColor),
                decoration: InputDecoration(
                  labelText: "Assunto:",
                  labelStyle: TextStyle(color: labelColor, fontWeight: FontWeight.w500),
                  border: InputBorder.none,
                  floatingLabelBehavior: FloatingLabelBehavior.never,
                  prefixText: "Assunto:  ",
                  prefixStyle: TextStyle(color: labelColor, fontSize: 16),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return "Informe o assunto";
                  }
                  return null;
                },
              ),
              Divider(color: dividerColor, thickness: 0.8),
              const SizedBox(height: 12),
              
              if (_attachments.isNotEmpty) ...[
                Wrap(
                  spacing: 8.0,
                  runSpacing: 8.0,
                  children: List.generate(_attachments.length, (index) {
                    final file = _attachments[index];
                    final sizeStr = file.size > 1024 * 1024 
                        ? '${(file.size / (1024 * 1024)).toStringAsFixed(1)} MB' 
                        : '${(file.size / 1024).toStringAsFixed(1)} KB';
                        
                    return Chip(
                      backgroundColor: isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7),
                      label: Text(
                        '${file.name} ($sizeStr)',
                        style: TextStyle(color: textColor, fontSize: 13),
                        overflow: TextOverflow.ellipsis,
                      ),
                      deleteIconColor: labelColor,
                      onDeleted: () => _removeAttachment(index),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      side: BorderSide.none,
                    );
                  }),
                ),
                const SizedBox(height: 12),
                Divider(color: dividerColor, thickness: 0.8),
                const SizedBox(height: 12),
              ],
              
              // Campo CORPO DA MENSAGEM
              TextFormField(
                controller: _bodyController,
                style: TextStyle(fontSize: 16, color: textColor, height: 1.4),
                maxLines: null,
                minLines: 15,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: "Escreva sua mensagem aqui...",
                  hintStyle: TextStyle(color: isDark ? Colors.white30 : const Color(0xFFC7C7CC)),
                  border: InputBorder.none,
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return "Escreva uma mensagem";
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
