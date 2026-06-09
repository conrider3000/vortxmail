class Account {
  final String email;
  final String grantId;
  final String accessToken;
  final String emoji;

  Account({
    required this.email,
    required this.grantId,
    required this.accessToken,
    this.emoji = '✉️',
  });

  Map<String, dynamic> toJson() {
    return {
      'email': email,
      'grantId': grantId,
      'accessToken': accessToken,
      'emoji': emoji,
    };
  }

  factory Account.fromJson(Map<String, dynamic> json) {
    return Account(
      email: json['email'] ?? '',
      grantId: json['grantId'] ?? '',
      accessToken: json['accessToken'] ?? '',
      emoji: json['emoji'] ?? '✉️',
    );
  }
}