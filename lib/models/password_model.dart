import 'package:flutter/material.dart';

/// Şifre kayıt modeli
class PasswordItem {
  PasswordItem({
    required this.localId,
    required this.title,
    required this.username,
    required this.password,
    required this.category,
    required this.notes,
    required this.url,
    this.serverId,
    this.synced = false,
    this.isDeleted = false,
    this.deletedAt,
    this.isFavorite = false,
    this.lastUsedAt,
    this.createdAt,
    this.totpSecret,
  });

  final String localId;
  int? serverId;
  String title;
  String username;
  String password;
  String category;
  String notes;
  String url;
  bool synced;
  bool isDeleted;
  DateTime? deletedAt;
  bool isFavorite;
  DateTime? lastUsedAt;
  DateTime? createdAt;
  String? totpSecret; // 2FA secret key

  factory PasswordItem.fromJson(Map<String, dynamic> json) {
    final rawId = json['serverId'];
    int? parsedId;
    if (rawId is int) parsedId = rawId;
    if (rawId is num) parsedId = rawId.toInt();
    if (rawId is String) parsedId = int.tryParse(rawId.trim());

    return PasswordItem(
      localId: (json['localId'] ?? '').toString(),
      serverId: parsedId,
      title: (json['title'] ?? '').toString(),
      username: (json['username'] ?? '').toString(),
      password: (json['password'] ?? '').toString(),
      category: (json['category'] ?? 'Kisisel').toString(),
      notes: (json['notes'] ?? '').toString(),
      url: (json['url'] ?? '').toString(),
      synced: json['synced'] == true,
      isDeleted: json['isDeleted'] == true,
      deletedAt: json['deletedAt'] != null
          ? DateTime.tryParse(json['deletedAt'].toString())
          : null,
      isFavorite: json['isFavorite'] == true,
      lastUsedAt: json['lastUsedAt'] != null
          ? DateTime.tryParse(json['lastUsedAt'].toString())
          : null,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
      totpSecret: json['totpSecret']?.toString(),
    );
  }

  factory PasswordItem.fromServer(Map<String, dynamic> json) {
    final rawId = json['id'];
    int? parsedId;
    if (rawId is int) parsedId = rawId;
    if (rawId is num) parsedId = rawId.toInt();
    if (rawId is String) parsedId = int.tryParse(rawId.trim());

    final serverId = parsedId;
    return PasswordItem(
      localId: serverId == null
          ? 'local_${DateTime.now().microsecondsSinceEpoch}'
          : 'srv_$serverId',
      serverId: serverId,
      title: (json['title'] ?? '').toString(),
      username: (json['username'] ?? '').toString(),
      password: (json['password'] ?? '').toString(),
      category: (json['category'] ?? 'Kisisel').toString(),
      notes: (json['notes'] ?? '').toString(),
      url: (json['url'] ?? '').toString(),
      synced: true,
      isDeleted: json['is_deleted'] == 1 || json['isDeleted'] == true,
      deletedAt: json['deleted_at'] != null
          ? DateTime.tryParse(json['deleted_at'].toString())
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'localId': localId,
      'serverId': serverId,
      'title': title,
      'username': username,
      'password': password,
      'category': category,
      'notes': notes,
      'url': url,
      'synced': synced,
      'isDeleted': isDeleted,
      'deletedAt': deletedAt?.toIso8601String(),
      'isFavorite': isFavorite,
      'lastUsedAt': lastUsedAt?.toIso8601String(),
      'createdAt': createdAt?.toIso8601String(),
      'totpSecret': totpSecret,
    };
  }

  Map<String, String> toApiPayload() {
    return <String, String>{
      'title': title,
      'username': username,
      'password': password,
      'category': category,
      'notes': notes,
      'url': url,
    };
  }

  PasswordItem copyWith({
    String? localId,
    int? serverId,
    String? title,
    String? username,
    String? password,
    String? category,
    String? notes,
    String? url,
    bool? synced,
    bool? isDeleted,
    DateTime? deletedAt,
    bool? isFavorite,
    DateTime? lastUsedAt,
    DateTime? createdAt,
    String? totpSecret,
  }) {
    return PasswordItem(
      localId: localId ?? this.localId,
      serverId: serverId ?? this.serverId,
      title: title ?? this.title,
      username: username ?? this.username,
      password: password ?? this.password,
      category: category ?? this.category,
      notes: notes ?? this.notes,
      url: url ?? this.url,
      synced: synced ?? this.synced,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
      isFavorite: isFavorite ?? this.isFavorite,
      lastUsedAt: lastUsedAt ?? this.lastUsedAt,
      createdAt: createdAt ?? this.createdAt,
      totpSecret: totpSecret ?? this.totpSecret,
    );
  }
}

/// Şifre güvenlik analiz sonucu
class PasswordSecurityReport {
  final int totalPasswords;
  final int weakPasswords;
  final int duplicatePasswords;
  final int oldPasswords; // 90 günden eski
  final List<PasswordItem> weakItems;
  final List<PasswordItem> duplicateItems;
  final Map<String, int> categoryCounts;
  final double averageStrength;

  PasswordSecurityReport({
    required this.totalPasswords,
    required this.weakPasswords,
    required this.duplicatePasswords,
    required this.oldPasswords,
    required this.weakItems,
    required this.duplicateItems,
    required this.categoryCounts,
    required this.averageStrength,
  });

  int get securityScore {
    if (totalPasswords == 0) return 100;
    final weakRatio = weakPasswords / totalPasswords;
    final duplicateRatio = duplicatePasswords / totalPasswords;
    final oldRatio = oldPasswords / totalPasswords;
    
    int score = 100;
    score -= (weakRatio * 40).round();
    score -= (duplicateRatio * 30).round();
    score -= (oldRatio * 20).round();
    
    return score.clamp(0, 100);
  }

  String get securityLevel {
    final score = securityScore;
    if (score >= 90) return 'Mükemmel';
    if (score >= 70) return 'İyi';
    if (score >= 50) return 'Orta';
    if (score >= 30) return 'Zayıf';
    return 'Kritik';
  }

  Color get securityColor {
    final score = securityScore;
    if (score >= 90) return Colors.greenAccent;
    if (score >= 70) return Colors.lightGreen;
    if (score >= 50) return Colors.orangeAccent;
    if (score >= 30) return Colors.deepOrange;
    return Colors.redAccent;
  }
}
