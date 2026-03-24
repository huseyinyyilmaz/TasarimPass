import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/password_model.dart';

/// Import/Export servisi
class ImportExportService {
  /// JSON olarak dışa aktar
  static Future<String> exportToJson(List<PasswordItem> items) async {
    final exportData = {
      'version': '2.0',
      'exportDate': DateTime.now().toIso8601String(),
      'count': items.where((i) => !i.isDeleted).length,
      'passwords': items
          .where((i) => !i.isDeleted)
          .map((i) => {
                'title': i.title,
                'username': i.username,
                'password': i.password,
                'category': i.category,
                'notes': i.notes,
                'createdAt': i.createdAt?.toIso8601String(),
              })
          .toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(exportData);
  }

  /// CSV olarak dışa aktar
  static Future<String> exportToCsv(List<PasswordItem> items) async {
    final buffer = StringBuffer();
    
    // Header
    buffer.writeln('Title,Username,Password,Category,Notes,Created');
    
    // Data
    for (final item in items.where((i) => !i.isDeleted)) {
      buffer.writeln(
        '${_escapeCsv(item.title)},'
        '${_escapeCsv(item.username)},'
        '${_escapeCsv(item.password)},'
        '${_escapeCsv(item.category)},'
        '${_escapeCsv(item.notes)},'
        '${_escapeCsv(item.createdAt?.toIso8601String() ?? '')}',
      );
    }
    
    return buffer.toString();
  }

  /// JSON'dan içe aktar
  static Future<List<PasswordItem>> importFromJson(String jsonString) async {
    final data = jsonDecode(jsonString) as Map<String, dynamic>;
    final passwords = data['passwords'] as List<dynamic>;
    
    return passwords.map((item) {
      final map = item as Map<String, dynamic>;
      return PasswordItem(
        localId: 'import_${DateTime.now().microsecondsSinceEpoch}_${map['title']}',
        title: map['title']?.toString() ?? '',
        username: map['username']?.toString() ?? '',
        password: map['password']?.toString() ?? '',
        url: map['url']?.toString() ?? '',
        category: map['category']?.toString() ?? 'Kisisel',
        notes: map['notes']?.toString() ?? '',
        synced: false,
        createdAt: DateTime.now(),
      );
    }).toList();
  }

  /// CSV'den içe aktar
  static Future<List<PasswordItem>> importFromCsv(String csvString) async {
    final lines = const LineSplitter().convert(csvString);
    if (lines.isEmpty) return [];

    // Header'ı atla
    final items = <PasswordItem>[];
    for (var i = 1; i < lines.length; i++) {
      final fields = _parseCsvLine(lines[i]);
      if (fields.isEmpty) continue;

      items.add(PasswordItem(
        localId: 'import_${DateTime.now().microsecondsSinceEpoch}_$i',
        title: fields.isNotEmpty ? fields[0] : '',
        username: fields.length > 1 ? fields[1] : '',
        password: fields.length > 2 ? fields[2] : '',
        url: fields.length > 5 ? fields[5] : '',
        category: fields.length > 3 ? fields[3] : 'Kisisel',
        notes: fields.length > 4 ? fields[4] : '',
        synced: false,
        createdAt: DateTime.now(),
      ));
    }

    return items;
  }

  /// Chrome şifre formatından içe aktar (CSV)
  static Future<List<PasswordItem>> importFromChromeCsv(String csvString) async {
    final lines = const LineSplitter().convert(csvString);
    if (lines.isEmpty) return [];

    // Chrome formatı: name,url,username,password,note
    final items = <PasswordItem>[];
    for (var i = 1; i < lines.length; i++) {
      final fields = _parseCsvLine(lines[i]);
      if (fields.length < 4) continue;

      items.add(PasswordItem(
        localId: 'chrome_${DateTime.now().microsecondsSinceEpoch}_$i',
        title: fields[0].isNotEmpty ? fields[0] : fields[1], // name veya url
        username: fields[2],
        password: fields[3],
        url: fields[1],
        category: 'Kisisel',
        notes: fields.length > 4 ? fields[4] : '',
        synced: false,
        createdAt: DateTime.now(),
      ));
    }

    return items;
  }

  /// Dosyayı paylaş
  static Future<void> shareExport(String content, String fileName) async {
    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/$fileName');
    await file.writeAsString(content);
    
    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'TasarımPass Yedek',
    );
  }

  /// CSV hücresini escape et
  static String _escapeCsv(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }

  /// CSV satırını parse et
  static List<String> _parseCsvLine(String line) {
    final result = <String>[];
    final buffer = StringBuffer();
    var inQuotes = false;

    for (var i = 0; i < line.length; i++) {
      final char = line[i];
      
      if (char == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          buffer.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (char == ',' && !inQuotes) {
        result.add(buffer.toString());
        buffer.clear();
      } else {
        buffer.write(char);
      }
    }
    
    result.add(buffer.toString());
    return result;
  }

  /// Şifreleri kontrol et (duplicate tespiti)
  static ImportResult validateImport(List<PasswordItem> newItems, List<PasswordItem> existingItems) {
    final existingSet = existingItems
        .where((i) => !i.isDeleted)
        .map((i) => '${i.title.toLowerCase()}:${i.username.toLowerCase()}')
        .toSet();

    final duplicates = <PasswordItem>[];
    final unique = <PasswordItem>[];

    for (final item in newItems) {
      final key = '${item.title.toLowerCase()}:${item.username.toLowerCase()}';
      if (existingSet.contains(key)) {
        duplicates.add(item);
      } else {
        unique.add(item);
      }
    }

    return ImportResult(
      total: newItems.length,
      duplicates: duplicates.length,
      unique: unique.length,
      duplicateItems: duplicates,
      uniqueItems: unique,
    );
  }
}

class ImportResult {
  final int total;
  final int duplicates;
  final int unique;
  final List<PasswordItem> duplicateItems;
  final List<PasswordItem> uniqueItems;

  ImportResult({
    required this.total,
    required this.duplicates,
    required this.unique,
    required this.duplicateItems,
    required this.uniqueItems,
  });
}
