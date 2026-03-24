import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Models
import 'models/password_model.dart';

// Services
import 'services/api_service.dart';
import 'services/autofill_bridge_service.dart';
import 'services/totp_service.dart';
import 'services/password_generator_service.dart';
import 'services/sync_scheduler_service.dart';
import 'services/auth_service.dart';

// Screens
import 'screens/splash_screen.dart';
import 'screens/security_report_screen.dart';
import 'screens/import_export_screen.dart';
import 'screens/totp_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/trash_screen.dart';

// Utils
import 'utils/constants.dart';
import 'utils/platform_catalog.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TasarimPassApp());
}

class TasarimPassApp extends StatelessWidget {
  const TasarimPassApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TasarimPass',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0E0E11),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF7C4DFF),
          secondary: Color(0xFF7C4DFF),
          surface: Color(0xFF1A1A20),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            foregroundColor: Colors.white,
            textStyle: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: Colors.white70,
            textStyle: const TextStyle(
              color: Colors.white70,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        useMaterial3: true,
        fontFamily: 'Roboto',
      ),
      initialRoute: '/',
      routes: {
        '/': (_) => const SplashScreen(),
        '/home': (_) => const VaultHomePage(),
      },
    );
  }
}

/// Ana şifre yönetim ekranı
class VaultHomePage extends StatefulWidget {
  const VaultHomePage({super.key});

  @override
  State<VaultHomePage> createState() => _VaultHomePageState();
}

class _VaultHomePageState extends State<VaultHomePage>
    with WidgetsBindingObserver {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  
  List<PasswordItem> _items = <PasswordItem>[];
  List<PasswordItem> _sortedActiveItems = <PasswordItem>[];
  List<PasswordItem> _visibleItems = <PasswordItem>[];
  List<int> _pendingDeleteServerIds = <int>[];
  List<int> _pendingRestoreServerIds = <int>[];
  final Set<String> _revealedIds = <String>{};
  final Set<String> _favoriteIds = <String>{};
  bool _sortedCacheDirty = true;

  bool _loading = true;
  bool _syncing = false;
  bool _autofillEnabled = false;
  String _selectedCategory = categoryAll;
  String _sortBy = 'title'; // title, recent, favorite

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_bootstrap());
    
    // Periyodik senkronizasyon kontrol� (her 5 dakika)
    _syncCheckTimer = Timer.periodic(
      const Duration(minutes: 5),
      (_) => unawaited(_checkScheduledSync()),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _syncCheckTimer?.cancel();
    super.dispose();
  }

  Timer? _syncCheckTimer;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshAutofillStatus());
      unawaited(_importPendingAutofillCaptures(showMessage: true));
      unawaited(_purgeExpiredTrash(showMessage: false));
      unawaited(_checkScheduledSync());
    }
  }
  
  Future<void> _checkScheduledSync() async {
    final shouldSync = await SyncSchedulerService.shouldSyncNow();
    if (shouldSync && mounted) {
      await _sync(showFeedback: false);
      await SyncSchedulerService.updateLastSync();
    }
  }

  Future<void> _bootstrap() async {
    await _loadLocal();
    await _purgeExpiredTrash(showMessage: false);
    
    // Favorileri yükle
    final prefs = await SharedPreferences.getInstance();
    final favorites = prefs.getStringList('favorite_ids') ?? [];
    _favoriteIds.addAll(favorites);
    
    // Favori durumunu güncelle
    for (var item in _items) {
      if (_favoriteIds.contains(item.localId)) {
        item.isFavorite = true;
      }
    }
    
    final recategorized = _autoClassifyItems();
    if (recategorized) {
      _markItemsChanged();
      _rebuildVisibleItems();
      await _saveLocal();
    }
    
    await _importPendingAutofillCaptures(showMessage: false);
    await _refreshAutofillStatus();
    await _saveAutofillCacheSnapshot();
    
    // Autofill servisini kontrol et ve �neri g�ster
    if (mounted) {
      _showAutofillSetupSuggestion();
    }
    
    if (!mounted) return;
    setState(() => _loading = false);
    unawaited(_sync(showFeedback: false));
  }
  
  Future<void> _showAutofillSetupSuggestion() async {
    if (!AutofillBridgeService.isSupported) return;
    if (_autofillEnabled) return;
    
    // Sadece bir kez g�ster (SharedPreferences kontrol�)
    final prefs = await SharedPreferences.getInstance();
    final hasShown = prefs.getBool('autofill_suggestion_shown') ?? false;
    if (hasShown) return;
    
    await prefs.setBool('autofill_suggestion_shown', true);
    
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A20),
        title: Row(
          children: [
            const Icon(Icons.auto_fix_high, color: Color(0xFF7C4DFF)),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Otomatik \u015Eifre Doldurma',
                style: TextStyle(color: Colors.white, fontSize: 18),
              ),
            ),
          ],
        ),
        content: const Text(
          'Di\u011Fer uygulamalarda \u015Fifrelerinizi otomatik doldurmak i\u00e7in '
          'TasarimPass Autofill servisini aktif edebilirsiniz.\n\n'
          '\u2022 Instagram, Twitter gibi uygulamalarda h\u0131zl\u0131 giri\u015F\n'
          '\u2022 Yeni hesaplarda otomatik \u015Fifre kaydetme\n'
          '\u2022 G\u00fcvenli \u015Fifre \u00f6nerileri',
          style: TextStyle(color: Colors.white70, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Sonra', style: TextStyle(color: Colors.white70)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              AutofillBridgeService.openAutofillSettings();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF7C4DFF),
            ),
            child: const Text('Ayarla', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _loadLocal() async {
    final prefs = await SharedPreferences.getInstance();

    final rawItems = prefs.getString(localPasswordsStorageKeyV2);
    if (rawItems != null && rawItems.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawItems);
        if (decoded is List) {
          _items = decoded
              .whereType<Map>()
              .map((raw) =>
                  PasswordItem.fromJson(Map<String, dynamic>.from(raw)))
              .where((item) => item.localId.trim().isNotEmpty)
              .toList(growable: true);
        }
      } catch (_) {
        _items = <PasswordItem>[];
      }
    }

    final rawDeleteList = prefs.getStringList(pendingDeleteStorageKeyV1);
    if (rawDeleteList != null) {
      _pendingDeleteServerIds = rawDeleteList
          .map((e) => int.tryParse(e.trim()))
          .whereType<int>()
          .toSet()
          .toList(growable: true);
    }

    final rawRestoreList = prefs.getStringList(pendingRestoreStorageKeyV1);
    if (rawRestoreList != null) {
      _pendingRestoreServerIds = rawRestoreList
          .map((e) => int.tryParse(e.trim()))
          .whereType<int>()
          .toSet()
          .toList(growable: true);
    }

    _markItemsChanged();
    _rebuildVisibleItems();
  }

  Future<void> _saveLocal() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      localPasswordsStorageKeyV2,
      jsonEncode(_items.map((e) => e.toJson()).toList(growable: false)),
    );
    await prefs.setStringList(
      pendingDeleteStorageKeyV1,
      _pendingDeleteServerIds.map((e) => e.toString()).toList(growable: false),
    );
    await prefs.setStringList(
      pendingRestoreStorageKeyV1,
      _pendingRestoreServerIds.map((e) => e.toString()).toList(growable: false),
    );
    await prefs.setStringList('favorite_ids', _favoriteIds.toList());
    await _saveAutofillCacheSnapshot();
  }

  Future<void> _refreshAutofillStatus() async {
    final enabled = await AutofillBridgeService.isAutofillEnabled();
    if (!mounted) return;
    if (_autofillEnabled == enabled) return;
    setState(() => _autofillEnabled = enabled);
  }

  Future<void> _saveAutofillCacheSnapshot() async {
    final rows = <Map<String, dynamic>>[];
    for (final item in _items) {
      if (item.isDeleted) continue;
      final username = item.username.trim();
      final password = item.password;
      if (password.isEmpty) continue;
      final normalizedTitle = normalizeTitleWithCatalog(item.title);
      final domain = inferDomainFromTitle(item.title) ?? '';
      rows.add(<String, dynamic>{
        'title': normalizedTitle,
        'username': username,
        'password': password,
        'domain': domain,
      });
    }
    await AutofillBridgeService.writeAutofillCache(rows);
  }

  Future<void> _importPendingAutofillCaptures(
      {required bool showMessage}) async {
    debugPrint('AUTOFILL: Checking pending captures...');
    final captures = await AutofillBridgeService.getPendingCaptures();
    debugPrint('AUTOFILL: Found ${captures.length} pending captures');
    if (captures.isEmpty) return;
    if (!mounted) return;
    
    // Bildirim göster
    if (showMessage && captures.isNotEmpty) {
      _showMessage('${captures.length} yeni kayıt onay bekliyor');
    }

    var added = 0;
    var skipped = 0;
    
    for (final row in captures) {
      final rawTitle = (row['title'] ?? '').toString().trim();
      final username = (row['username'] ?? '').toString().trim();
      final password = (row['password'] ?? '').toString();
      final sourcePackage = (row['sourcePackage'] ?? '').toString();
      final captureId = row['id'] as int? ?? 0;
      
      if (password.isEmpty) continue;

      final title = rawTitle.isEmpty
          ? normalizeTitleWithCatalog((row['domain'] ?? '').toString())
          : normalizeTitleWithCatalog(rawTitle);
      final safeTitle = title.isEmpty ? 'Yeni Kay\u0131t' : title;
      
      // Zaten var mı kontrol et
      if (_containsCredential(
        title: safeTitle,
        username: username,
        password: password,
      )) {
        // Zaten varsa pending'ten sil
        await AutofillBridgeService.removePendingCapture(captureId);
        continue;
      }

      // Kullanıcıya dialog göster
      final shouldAdd = await _showAutofillCaptureDialog(
        title: safeTitle,
        username: username,
        sourcePackage: sourcePackage,
      );

      if (shouldAdd == true) {
        _items.add(
          PasswordItem(
            localId: 'local_${DateTime.now().microsecondsSinceEpoch}_af_$added',
            title: safeTitle,
            username: username,
            password: password,
            url: '',
            category: inferCategoryFromTitle(safeTitle),
            notes: 'Autofill kayd\u0131',
            synced: false,
            createdAt: DateTime.now(),
          ),
        );
        added++;
        // Eklendiyse pending'ten sil
        await AutofillBridgeService.removePendingCapture(captureId);
      } else {
        // Eklenmediyse pending'te kalsın (kullanıcı sonra tekrar deneyebilir)
        skipped++;
      }
    }

    if (added == 0 && skipped == 0) return;

    await _saveLocal();
    _markItemsChanged();
    _rebuildVisibleItems();
    if (mounted) {
      setState(() {});
      if (showMessage && added > 0) {
        _showMessage('$added kay\u0131t Autofill ile eklendi.');
      }
    }
    unawaited(_sync(showFeedback: false));
  }

  Future<bool?> _showAutofillCaptureDialog({
    required String title,
    required String username,
    required String sourcePackage,
  }) async {
    if (!mounted) return false;
    
    final appName = sourcePackage.isNotEmpty 
        ? sourcePackage.split('.').last 
        : 'Di\u011Fer uygulama';
    final displayUsername = username.isEmpty
        ? 'Algılanamadı (sadece şifre yakalandı)'
        : username;
    
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A20),
        title: Row(
          children: [
            const Icon(Icons.auto_fix_high, color: Color(0xFF7C4DFF)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Yeni \u015Eifre Kaydet',
                style: const TextStyle(color: Colors.white, fontSize: 18),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$appName uygulamas\u0131nda yeni bir hesap tespit edildi.',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.8)),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF24242D),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF2C2C38)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _buildFavicon(title),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Kullan\u0131c\u0131: $displayUsername',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Bu \u015Fifreyi TasarimPass\'e kaydetmek ister misiniz?',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.6),
                fontSize: 13,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Atla', style: TextStyle(color: Colors.white70)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF7C4DFF),
            ),
            child: const Text('Kaydet', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  bool _containsCredential({
    required String title,
    required String username,
    required String password,
  }) {
    final titleKey = normalizeTitleWithCatalog(title).toLowerCase();
    final userKey = username.trim().toLowerCase();
    return _items.any((item) {
      if (item.isDeleted) return false;
      final itemTitle = normalizeTitleWithCatalog(item.title).toLowerCase();
      final itemUser = item.username.trim().toLowerCase();
      if (itemTitle != titleKey || item.password != password) return false;
      if (userKey.isEmpty) {
        return true;
      }
      return itemUser == userKey;
    });
  }

  bool _autoClassifyItems() {
    var changed = false;
    for (final item in _items) {
      if (item.isDeleted) continue;
      final inferred = inferCategoryFromTitle(item.title);
      final current = normalizeCategory(item.category);
      if (current == categoryPersonal && inferred != current) {
        item.category = inferred;
        item.synced = false;
        changed = true;
      }
    }
    return changed;
  }

  int get _pendingCount {
    final unsynced = _items.where((item) => !item.synced).length;
    return unsynced +
        _pendingDeleteServerIds.length +
        _pendingRestoreServerIds.length;
  }

  void _markItemsChanged() {
    _sortedCacheDirty = true;
  }

  void _rebuildVisibleItems() {
    if (_sortedCacheDirty) {
      _sortedActiveItems =
          _items.where((item) => !item.isDeleted).toList(growable: false);
      
      // Sıralama
      switch (_sortBy) {
        case 'favorite':
          _sortedActiveItems.sort((a, b) {
            if (a.isFavorite && !b.isFavorite) return -1;
            if (!a.isFavorite && b.isFavorite) return 1;
            return a.title.toLowerCase().compareTo(b.title.toLowerCase());
          });
          break;
        case 'recent':
          _sortedActiveItems.sort((a, b) {
            final aTime = a.lastUsedAt ?? a.createdAt ?? DateTime(2000);
            final bTime = b.lastUsedAt ?? b.createdAt ?? DateTime(2000);
            return bTime.compareTo(aTime);
          });
          break;
        default:
          _sortedActiveItems.sort(
            (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
          );
      }
      
      _sortedCacheDirty = false;
    }

    _visibleItems = _sortedActiveItems.where((item) {
      if (_selectedCategory != categoryAll &&
          item.category != _selectedCategory) {
        return false;
      }
      return true;
    }).toList(growable: false);
  }

  List<PasswordItem> get _trashItems =>
      _items.where((item) => item.isDeleted).toList(growable: false);

  Future<int> _purgeExpiredTrash({required bool showMessage}) async {
    final now = DateTime.now();
    final removed = _items.where((item) {
      if (!item.isDeleted) return false;
      final deletedAt = item.deletedAt;
      if (deletedAt == null) return false;
      return now.difference(deletedAt).inDays >= trashRetentionDays;
    }).toList(growable: false);

    if (removed.isEmpty) return 0;

    final removedLocalIds = removed.map((e) => e.localId).toSet();
    final removedServerIds = removed.map((e) => e.serverId).whereType<int>();

    void mutate() {
      _items.removeWhere((item) => removedLocalIds.contains(item.localId));
      _favoriteIds.removeWhere((id) => removedLocalIds.contains(id));
      _revealedIds.removeWhere((id) => removedLocalIds.contains(id));
      _pendingRestoreServerIds
          .removeWhere((id) => removedServerIds.contains(id));
      for (final serverId in removedServerIds) {
        if (!_pendingDeleteServerIds.contains(serverId)) {
          _pendingDeleteServerIds.add(serverId);
        }
      }
      _markItemsChanged();
      _rebuildVisibleItems();
    }

    if (mounted) {
      setState(mutate);
    } else {
      mutate();
    }

    await _saveLocal();
    if (showMessage && mounted) {
      _showMessage(
        '${removed.length} kayit, 7 gunluk sure doldugu icin kalici silindi.',
      );
    }
    return removed.length;
  }

  Future<void> _openSecurityReport() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => SecurityReportScreen(items: _items)),
    );
  }

  Future<void> _openImportExport() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ImportExportScreen(
          items: _items,
          onImport: (newItems) async {
            setState(() {
              _items.addAll(newItems);
              _markItemsChanged();
              _rebuildVisibleItems();
            });
            await _saveLocal();
            unawaited(_sync(showFeedback: false));
          },
        ),
      ),
    );
  }

  Future<void> _openSettings() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SettingsScreen(
          onLogout: () {},
          onReset: () {
            setState(() {
              _items.clear();
              _favoriteIds.clear();
              _markItemsChanged();
              _rebuildVisibleItems();
            });
          },
        ),
      ),
    );
  }

  Future<void> _openTrash() async {
    await _purgeExpiredTrash(showMessage: false);
    if (!mounted) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TrashScreen(
          items: _trashItems,
          retention: const Duration(days: trashRetentionDays),
          onRestore: _restoreFromTrash,
          onDeletePermanently: _deletePermanentlyFromTrash,
        ),
      ),
    );
  }

  Future<void> _restoreFromTrash(PasswordItem item) async {
    final index = _items.indexWhere((it) => it.localId == item.localId);
    if (index == -1) return;

    final serverId = _items[index].serverId;
    setState(() {
      _items[index].isDeleted = false;
      _items[index].deletedAt = null;
      _items[index].synced = serverId != null;
      if (serverId != null) {
        _pendingDeleteServerIds.remove(serverId);
        if (!_pendingRestoreServerIds.contains(serverId)) {
          _pendingRestoreServerIds.add(serverId);
        }
      }
      _markItemsChanged();
      _rebuildVisibleItems();
    });

    await _saveLocal();
    unawaited(_sync(showFeedback: false));
    if (mounted) {
      _showMessage('Kayit geri yuklendi.');
    }
  }

  Future<void> _deletePermanentlyFromTrash(PasswordItem item) async {
    final index = _items.indexWhere((it) => it.localId == item.localId);
    if (index == -1) return;

    final serverId = _items[index].serverId;
    setState(() {
      _favoriteIds.remove(_items[index].localId);
      _revealedIds.remove(_items[index].localId);
      _items.removeAt(index);
      if (serverId != null) {
        _pendingRestoreServerIds.remove(serverId);
        if (!_pendingDeleteServerIds.contains(serverId)) {
          _pendingDeleteServerIds.add(serverId);
        }
      }
      _markItemsChanged();
      _rebuildVisibleItems();
    });

    await _saveLocal();
    if (serverId != null) {
      final deleted = await ApiService.deleteTrashItemPermanently(serverId);
      if (deleted) {
        _pendingDeleteServerIds.remove(serverId);
        await _saveLocal();
      }
    }
    unawaited(_sync(showFeedback: false));
    if (mounted) {
      _showMessage('Kayit kalici olarak silindi.');
    }
  }

  void _openFromMenu(Future<void> Function() action) {
    Navigator.pop(context);
    unawaited(action());
  }

  Widget _buildQuickMenu() {
    return Drawer(
      backgroundColor: const Color(0xFF111117),
      child: SafeArea(
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.dashboard_customize, color: Colors.white),
              title: const Text(
                'Hizli Menu',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                ),
              ),
              subtitle: Text(
                'Bekleyen islem: $_pendingCount',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.65)),
              ),
            ),
            const Divider(height: 1, color: Color(0x3322222A)),
            ListTile(
              leading: const Icon(Icons.security, color: Colors.white70),
              title: const Text('Guvenlik Raporu'),
              onTap: () => _openFromMenu(_openSecurityReport),
            ),
            ListTile(
              leading: const Icon(Icons.import_export, color: Colors.white70),
              title: const Text('Yedekleme Merkezi'),
              onTap: () => _openFromMenu(_openImportExport),
            ),
            ListTile(
              leading: const Icon(Icons.delete_sweep, color: Colors.white70),
              title: const Text('Geri Donusum Kutusu'),
              onTap: () => _openFromMenu(_openTrash),
            ),
            ListTile(
              leading: const Icon(Icons.settings, color: Colors.white70),
              title: const Text('Ayarlar'),
              onTap: () => _openFromMenu(_openSettings),
            ),
            ListTile(
              leading: _syncing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync, color: Colors.white70),
              title: const Text('Senkronize Et'),
              onTap: _syncing
                  ? null
                  : () => _openFromMenu(() => _sync(showFeedback: true)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sync({required bool showFeedback}) async {
    if (_syncing) return;
    if (mounted) {
      setState(() => _syncing = true);
    }

    try {
      final available = await ApiService.isServerAvailable();
      if (!available) {
        if (showFeedback) {
          _showMessage('Sunucuya ula\u015F\u0131lamad\u0131. De\u011Fi\u015Fiklikler localde tutuldu.');
        }
        return;
      }

      await _flushPendingRestores();
      await _flushPendingDeletes();
      await _flushUnsyncedItems();

      final remote = await ApiService.getPasswords();
      _mergeRemote(remote);
      await _saveLocal();

      if (showFeedback) {
        _showMessage('Senkronizasyon tamamland\u0131.');
      }
    } catch (e) {
      if (showFeedback) {
        _showMessage('Senkronizasyon hatas\u0131: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _syncing = false);
      }
    }
  }

  Future<void> _flushPendingDeletes() async {
    if (_pendingDeleteServerIds.isEmpty) return;

    final queue = List<int>.from(_pendingDeleteServerIds);
    for (final serverId in queue) {
      final ok = await ApiService.deletePassword(serverId);
      if (!ok) break;
      _pendingDeleteServerIds.remove(serverId);
    }
  }

  Future<void> _flushPendingRestores() async {
    if (_pendingRestoreServerIds.isEmpty) return;

    final queue = List<int>.from(_pendingRestoreServerIds);
    for (final serverId in queue) {
      final ok = await ApiService.restoreTrashItem(serverId);
      if (!ok) break;
      _pendingRestoreServerIds.remove(serverId);
    }
  }

  Future<void> _flushUnsyncedItems() async {
    for (final item in _items.where((it) => !it.synced)) {
      if (item.serverId == null) {
        final createdId = await ApiService.addPassword(item.toApiPayload());
        if (createdId == null) break;
        item.serverId = createdId;
        item.synced = true;
        continue;
      }

      final ok =
          await ApiService.updatePassword(item.serverId!, item.toApiPayload());
      if (!ok) break;
      item.synced = true;
    }
  }

  void _mergeRemote(List<Map<String, dynamic>> remoteRows) {
    final pendingDeletes = _pendingDeleteServerIds.toSet();
    final remoteItems = remoteRows
        .map(PasswordItem.fromServer)
        .where(
          (item) =>
              item.serverId == null || !pendingDeletes.contains(item.serverId),
        )
        .toList(growable: false);
    final localUnsynced = _items
        .where(
          (item) =>
              item.isDeleted ||
              item.serverId == null ||
              !item.synced ||
              (item.serverId != null &&
                  _pendingRestoreServerIds.contains(item.serverId)),
        )
        .toList(growable: false);

    _items = <PasswordItem>[...remoteItems];

    final existingLocalIds = _items.map((e) => e.localId).toSet();
    for (final local in localUnsynced) {
      if (existingLocalIds.add(local.localId)) {
        _items.add(local);
      }
    }
    _autoClassifyItems();
    _markItemsChanged();
    _rebuildVisibleItems();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _toggleFavorite(PasswordItem item) async {
    setState(() {
      item.isFavorite = !item.isFavorite;
      if (item.isFavorite) {
        _favoriteIds.add(item.localId);
      } else {
        _favoriteIds.remove(item.localId);
      }
      _markItemsChanged();
      _rebuildVisibleItems();
    });
    await _saveLocal();
  }

  Future<void> _updateItem(PasswordItem updated) async {
    final index = _items.indexWhere((i) => i.localId == updated.localId);
    if (index != -1) {
      setState(() {
        _items[index] = updated;
        _markItemsChanged();
        _rebuildVisibleItems();
      });
      await _saveLocal();
      unawaited(_sync(showFeedback: false));
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _visibleItems;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFF0E0E11),
      drawer: _buildQuickMenu(),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0E0E11),
        elevation: 0,
        centerTitle: true,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/Beyaz.png', width: 36, height: 36),
            const SizedBox(width: 10),
            const Text('TasarimPass'),
          ],
        ),
        actions: [
          if (_pendingCount > 0)
            Center(
              child: Container(
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.orange,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$_pendingCount',
                  style: const TextStyle(
                    color: Colors.black,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _onAddOrEdit(),
        icon: const Icon(Icons.add),
        label: const Text('Yeni \u015Eifre'),
        backgroundColor: const Color(0xFF7C4DFF),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Kategoriler
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    children: [
                      _categoryChip(categoryAll),
                      ...passwordCategories.map(_categoryChip),
                    ],
                  ),
                ),
                // Sıralama
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      Text(
                        '${items.length} \u015Fifre',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.6),
                          fontSize: 13,
                        ),
                      ),
                      const Spacer(),
                      DropdownButton<String>(
                        value: _sortBy,
                        dropdownColor: const Color(0xFF1B1B21),
                        underline: const SizedBox.shrink(),
                        icon: Icon(Icons.sort, color: Colors.white.withValues(alpha: 0.6)),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 13,
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'title',
                            child: Row(
                              children: [
                                Icon(Icons.sort_by_alpha, size: 16),
                                SizedBox(width: 8),
                                Text('\u0130sim'),
                              ],
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'recent',
                            child: Row(
                              children: [
                                Icon(Icons.access_time, size: 16),
                                SizedBox(width: 8),
                                Text('Son Kullan\u0131lan'),
                              ],
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'favorite',
                            child: Row(
                              children: [
                                Icon(Icons.favorite, size: 16),
                                SizedBox(width: 8),
                                Text('Favoriler'),
                              ],
                            ),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setState(() {
                              _sortBy = value;
                              _markItemsChanged();
                              _rebuildVisibleItems();
                            });
                          }
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                // Liste
                Expanded(
                  child: items.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.lock_outline,
                                size: 64,
                                color: Colors.white.withValues(alpha: 0.3),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Kay\u0131t yok',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.6),
                                  fontSize: 18,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Yeni \u015Fifre eklemek i\u00E7in + butonuna t\u0131klay\u0131n',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.4),
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 90),
                          itemCount: items.length,
                          itemBuilder: (context, index) {
                            final item = items[index];
                            return _passwordCard(item);
                          },
                        ),
                ),
              ],
            ),
    );
  }

  Widget _categoryChip(String category) {
    final selected = _selectedCategory == category;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: ChoiceChip(
        selected: selected,
        label: Text(category),
        onSelected: (_) {
          if (_selectedCategory == category) return;
          setState(() {
            _selectedCategory = category;
            _rebuildVisibleItems();
          });
        },
        selectedColor: const Color(0xFF7C4DFF),
        backgroundColor: const Color(0xFF1C1C24),
        labelStyle: TextStyle(
          color: selected ? Colors.white : Colors.white70,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
    );
  }

  Widget _passwordCard(PasswordItem item) {
    final revealed = _revealedIds.contains(item.localId);
    final maskLength = item.password.isEmpty
        ? 8
        : (item.password.length < 8
            ? 8
            : (item.password.length > 24 ? 24 : item.password.length));
    final hiddenText = List<String>.filled(maskLength, '*').join();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A22),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF2A2A34)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _buildFavicon(item.title),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              normalizeTitleWithCatalog(item.title),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 18,
                              ),
                            ),
                          ),
                          if (item.isFavorite)
                            const Icon(
                              Icons.favorite,
                              color: Colors.redAccent,
                              size: 16,
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.username,
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2B2145),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    item.category,
                    style: const TextStyle(color: Color(0xFFBDA6FF)),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  item.synced ? Icons.cloud_done : Icons.cloud_upload,
                  color: item.synced ? Colors.greenAccent : Colors.orangeAccent,
                  size: 20,
                ),
              ],
            ),
            const SizedBox(height: 12),
            SelectableText(
              revealed ? item.password : hiddenText,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 28,
                letterSpacing: 1.2,
              ),
            ),
            if (item.notes.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(item.notes, style: const TextStyle(color: Colors.white54)),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                IconButton(
                  onPressed: () => _toggleReveal(item.localId),
                  icon: Icon(
                    revealed ? Icons.visibility_off : Icons.visibility,
                    color: Colors.white70,
                  ),
                  tooltip: revealed ? 'Gizle' : 'G�ster',
                ),
                IconButton(
                  onPressed: () => _copyPassword(item.password),
                  icon: const Icon(Icons.copy, color: Colors.white70),
                  tooltip: 'Kopyala',
                ),
                IconButton(
                  onPressed: () => _toggleFavorite(item),
                  icon: Icon(
                    item.isFavorite ? Icons.favorite : Icons.favorite_border,
                    color: item.isFavorite ? Colors.redAccent : Colors.white70,
                  ),
                  tooltip: 'Favori',
                ),
                if (item.totpSecret != null) ...[
                  IconButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TotpScreen(
                          item: item,
                          onUpdate: _updateItem,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.timer, color: Colors.greenAccent),
                    tooltip: '2FA Kodu',
                  ),
                ],
                const Spacer(),
                IconButton(
                  onPressed: () => _onAddOrEdit(item: item),
                  icon: const Icon(Icons.edit, color: Colors.white70),
                  tooltip: 'D�zenle',
                ),
                IconButton(
                  onPressed: () => _onDelete(item),
                  icon: const Icon(Icons.delete, color: Colors.redAccent),
                  tooltip: 'Sil',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFavicon(String title) {
    final normalizedTitle = normalizeTitleWithCatalog(title);
    final domain = inferDomainFromTitle(title);
    
    if (domain == null || domain.isEmpty) {
      return _fallbackAvatar(normalizedTitle);
    }
    
    // Google favicon servisi
    final faviconUrl = 'https://www.google.com/s2/favicons?domain=$domain&sz=128';
    
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.network(
        faviconUrl,
        width: 40,
        height: 40,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return _fallbackAvatar(normalizedTitle);
        },
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0xFF2C2C38),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white54,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _fallbackAvatar(String title) {
    final text = title.trim();
    return CircleAvatar(
      radius: 20,
      backgroundColor: const Color(0xFF2C2C38),
      child: Text(
        text.isEmpty ? '?' : text[0].toUpperCase(),
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Future<void> _toggleReveal(String localId) async {
    if (_revealedIds.contains(localId)) {
      setState(() => _revealedIds.remove(localId));
      return;
    }

    // Biyometrik dogrulama kontrolu
    final canUseBio = await AuthService.canCheckBiometrics();
    final hasEnrolled = await AuthService.hasBiometricsEnrolled();
    
    if (!canUseBio || !hasEnrolled) {
      _showMessage('Biyometrik dogrulama ayarlanmamis. Ayarlar > Guvenlik bolumunden ayarlayin.');
      return;
    }

    final authenticated = await AuthService.authenticateWithBiometrics(
      localizedReason: 'Sifreyi goruntulemek icin parmak izinizi kullanin',
      stickyAuth: true,
    );

    if (authenticated) {
      setState(() => _revealedIds.add(localId));
      
      // Son kullanim zamanini guncelle
      final item = _items.firstWhere((i) => i.localId == localId);
      item.lastUsedAt = DateTime.now();
      await _saveLocal();
    } else {
      _showMessage('Biyometrik dogrulama basarisiz');
    }
  }

  Future<void> _copyPassword(String password) async {
    await Clipboard.setData(ClipboardData(text: password));
    _showMessage('Sifre kopyalandi. 30 sn sonra pano temizlenecek.');

    Future<void>.delayed(const Duration(seconds: 30), () async {
      final current = await Clipboard.getData('text/plain');
      if (current?.text == password) {
        await Clipboard.setData(const ClipboardData(text: ''));
      }
    });
  }

  Future<void> _onAddOrEdit({PasswordItem? item}) async {
    if (item != null) {
      // Biyometrik dogrulama kontrolu
      final canUseBio = await AuthService.canCheckBiometrics();
      final hasEnrolled = await AuthService.hasBiometricsEnrolled();
      
      if (!canUseBio || !hasEnrolled) {
        _showMessage('Biyometrik dogrulama ayarlanmamis. Ayarlar > Guvenlik bolumunden ayarlayin.');
        return;
      }

      final authenticated = await AuthService.authenticateWithBiometrics(
        localizedReason: 'Sifreyi duzenlemek icin parmak izinizi kullanin',
        stickyAuth: true,
      );
      if (!authenticated) {
        _showMessage('Biyometrik dogrulama basarisiz');
        return;
      }
    }

    if (!mounted) return;

    final result = await showModalBottomSheet<PasswordEditorResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF17171D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => PasswordEditorSheet(existing: item),
    );

    if (result == null) return;

    if (item == null) {
      final newItem = PasswordItem(
        localId: 'local_${DateTime.now().microsecondsSinceEpoch}',
        title: result.title,
        username: result.username,
        password: result.password,
        category: result.category,
        notes: result.notes,
        url: result.url,
        totpSecret: result.totpSecret,
        createdAt: DateTime.now(),
      );
      setState(() {
        _items.add(newItem);
        _markItemsChanged();
        _rebuildVisibleItems();
      });
      await _saveLocal();
      unawaited(_sync(showFeedback: false));
      _showMessage('Sifre kaydedildi');
    } else {
      setState(() {
        item.title = result.title;
        item.username = result.username;
        item.password = result.password;
        item.category = result.category;
        item.notes = result.notes;
        item.url = result.url;
        item.totpSecret = result.totpSecret;
        item.synced = false;
        _markItemsChanged();
        _rebuildVisibleItems();
      });
      await _saveLocal();
      unawaited(_sync(showFeedback: false));
      _showMessage('Sifre guncellendi');
    }
  }

  Future<void> _onDelete(PasswordItem item) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1B1B20),
        title: const Text('Kaydi Sil', style: TextStyle(color: Colors.white)),
        content: const Text(
          'Kayit geri donusum kutusuna tasinacak. 7 gun boyunca geri yukleyebilirsiniz.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Iptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            child: const Text('Sil', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    final index = _items.indexWhere((it) => it.localId == item.localId);
    if (index != -1) {
      setState(() {
        final serverId = _items[index].serverId;
        if (serverId != null && !_pendingDeleteServerIds.contains(serverId)) {
          _pendingDeleteServerIds.add(serverId);
        }
        _items[index].isDeleted = true;
        _items[index].deletedAt = DateTime.now();
        _items[index].synced = true;
        _revealedIds.remove(item.localId);
        _markItemsChanged();
        _rebuildVisibleItems();
      });
    }

    await _saveLocal();
    unawaited(_sync(showFeedback: false));

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Kayit geri donusum kutusuna tasindi'),
          backgroundColor: Colors.orange,
          duration: Duration(seconds: 3),
        ),
      );
    }
  }
}

// Şifre editör sonuç sınıfı
class PasswordEditorResult {
  final String title;
  final String username;
  final String password;
  final String category;
  final String notes;
  final String url;
  final String? totpSecret;

  const PasswordEditorResult({
    required this.title,
    required this.username,
    required this.password,
    required this.category,
    required this.notes,
    required this.url,
    this.totpSecret,
  });
}

// Şifre editör bottom sheet
class PasswordEditorSheet extends StatefulWidget {
  final PasswordItem? existing;

  const PasswordEditorSheet({super.key, this.existing});

  @override
  State<PasswordEditorSheet> createState() => _PasswordEditorSheetState();
}

class _PasswordEditorSheetState extends State<PasswordEditorSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _usernameController;
  late final TextEditingController _passwordController;
  late final TextEditingController _notesController;
  late final TextEditingController _urlController;
  late final TextEditingController _totpController;
  late final FocusNode _titleFocusNode;

  late String _category;
  bool _obscure = true;
  bool _categoryManuallyChanged = false;
  bool _showTitleSuggestions = true;
  int _passwordLength = 16;
  bool _includeUpper = true;
  bool _includeLower = true;
  bool _includeNumbers = true;
  bool _includeSpecial = true;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleController = TextEditingController(text: e?.title ?? '');
    _usernameController = TextEditingController(text: e?.username ?? '');
    _passwordController = TextEditingController(text: e?.password ?? '');
    _notesController = TextEditingController(text: e?.notes ?? '');
    _urlController = TextEditingController(text: e?.url ?? '');
    _totpController = TextEditingController(text: e?.totpSecret ?? '');
    _titleFocusNode = FocusNode();
    _showTitleSuggestions = e == null;
    _category = normalizeCategory(e?.category);
    if (!passwordCategories.contains(_category)) {
      _category = categoryPersonal;
    }
    
    // Ba�l�k alan�na odaklan�nca hemen �nerileri g�ster
    _titleFocusNode.addListener(() {
      if (_titleFocusNode.hasFocus && mounted) {
        setState(() {
          _showTitleSuggestions = true;
        });
      }
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _notesController.dispose();
    _urlController.dispose();
    _totpController.dispose();
    _titleFocusNode.dispose();
    super.dispose();
  }

  void _save() {
    final title = _titleController.text.trim();
    final password = _passwordController.text;

    if (title.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ba\u015Fl\u0131k ve \u015Fifre zorunludur.')),
      );
      return;
    }

    Navigator.pop(
      context,
      PasswordEditorResult(
        title: normalizeTitleWithCatalog(title),
        username: _usernameController.text.trim(),
        password: password,
        category: _resolvedCategory(title),
        notes: _notesController.text.trim(),
        url: _urlController.text.trim(),
        totpSecret: _totpController.text.trim().isEmpty
            ? null
            : _totpController.text.trim(),
      ),
    );
  }

  String _resolvedCategory(String title) {
    if (_categoryManuallyChanged) {
      return normalizeCategory(_category);
    }
    return inferCategoryFromTitle(title);
  }

  List<PlatformSuggestion> get _titleSuggestions {
    return searchPlatformSuggestions(_titleController.text, limit: 6);
  }

  void _applySuggestion(PlatformSuggestion suggestion) {
    setState(() {
      _titleController.text = suggestion.title;
      _titleController.selection = TextSelection.collapsed(
        offset: suggestion.title.length,
      );
      _category = normalizeCategory(suggestion.category);
      _categoryManuallyChanged = false;
      _showTitleSuggestions = false;
    });
    // Klavyeyi kapat
    FocusScope.of(context).unfocus();
  }

  void _generatePassword() {
    final password = PasswordGeneratorService.generate(
      length: _passwordLength,
      includeUppercase: _includeUpper,
      includeLowercase: _includeLower,
      includeNumbers: _includeNumbers,
      includeSpecial: _includeSpecial,
    );
    setState(() => _passwordController.text = password);
  }

  void _showPasswordGenerator() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1A1A20),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '\u015Eifre \u00DCretici',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Uzunluk: $_passwordLength',
                style: const TextStyle(color: Colors.white),
              ),
              Slider(
                value: _passwordLength.toDouble(),
                min: 8,
                max: 64,
                divisions: 56,
                activeColor: const Color(0xFF7C4DFF),
                onChanged: (v) => setState(() => _passwordLength = v.round()),
              ),
              CheckboxListTile(
                title: const Text('B\u00FCy\u00FCk Harf', style: TextStyle(color: Colors.white)),
                value: _includeUpper,
                onChanged: (v) => setState(() => _includeUpper = v!),
                activeColor: const Color(0xFF7C4DFF),
              ),
              CheckboxListTile(
                title: const Text('K\u00FC\u00E7\u00FCk Harf', style: TextStyle(color: Colors.white)),
                value: _includeLower,
                onChanged: (v) => setState(() => _includeLower = v!),
                activeColor: const Color(0xFF7C4DFF),
              ),
              CheckboxListTile(
                title: const Text('Rakam', style: TextStyle(color: Colors.white)),
                value: _includeNumbers,
                onChanged: (v) => setState(() => _includeNumbers = v!),
                activeColor: const Color(0xFF7C4DFF),
              ),
              CheckboxListTile(
                title: const Text('\u00D6zel Karakter', style: TextStyle(color: Colors.white)),
                value: _includeSpecial,
                onChanged: (v) => setState(() => _includeSpecial = v!),
                activeColor: const Color(0xFF7C4DFF),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    _generatePassword();
                    Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF7C4DFF),
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 54),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    textStyle: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Text('\u015Eifre \u00DCret', style: TextStyle(color: Colors.white)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  int _passwordStrengthScore(String password) {
    if (password.isEmpty) return 0;
    var score = 0;
    if (password.length >= 8) score++;
    if (password.length >= 12) score++;
    if (RegExp(r'[A-Z]').hasMatch(password) &&
        RegExp(r'[a-z]').hasMatch(password)) {
      score++;
    }
    if (RegExp(r'[0-9]').hasMatch(password)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(password)) score++;
    return score.clamp(0, 4);
  }

  Color _strengthColor(int score) {
    switch (score) {
      case 0:
      case 1:
        return Colors.redAccent;
      case 2:
        return Colors.orangeAccent;
      case 3:
        return Colors.amber;
      default:
        return Colors.greenAccent;
    }
  }

  String _strengthLabel(int score) {
    switch (score) {
      case 0:
      case 1:
        return '\u00C7ok zay\u0131f';
      case 2:
        return 'Orta';
      case 3:
        return 'G\u00FC\u00E7l\u00FC';
      default:
        return '\u00C7ok g\u00FC\u00E7l\u00FC';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return GestureDetector(
      onTap: () {
        // D��ar� t�klay�nca �nerileri kapat
        if (_showTitleSuggestions) {
          setState(() => _showTitleSuggestions = false);
        }
        FocusScope.of(context).unfocus();
      },
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isEdit ? '\u015Eifreyi D\u00FCzenle' : 'Yeni \u015Eifre Ekle',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              focusNode: _titleFocusNode,
              controller: _titleController,
              style: const TextStyle(color: Colors.white),
              onSubmitted: (_) => setState(() => _showTitleSuggestions = false),
              onChanged: (value) {
                final detected = inferCategoryFromTitle(value);
                setState(() {
                  _showTitleSuggestions = true;
                  if (!_categoryManuallyChanged) {
                    _category = normalizeCategory(detected);
                  }
                });
              },
              decoration: InputDecoration(
                labelText: 'Ba\u015Fl\u0131k *',
                labelStyle: const TextStyle(color: Colors.white70),
                filled: true,
                fillColor: const Color(0xFF24242D),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            if (_showTitleSuggestions && _titleSuggestions.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                constraints: const BoxConstraints(maxHeight: 280),
                decoration: BoxDecoration(
                  color: const Color(0xFF1D1D24),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF2C2C38)),
                ),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _titleSuggestions.length,
                  itemBuilder: (context, index) {
                    final suggestion = _titleSuggestions[index];
                    return ListTile(
                      dense: true,
                      leading: _buildSuggestionIcon(suggestion),
                      title: Text(
                        suggestion.title,
                        style: const TextStyle(color: Colors.white),
                      ),
                      subtitle: Text(
                        suggestion.type,
                        style: const TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2B2145),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          suggestion.category,
                          style: const TextStyle(
                            color: Color(0xFFBDA6FF),
                            fontSize: 12,
                          ),
                        ),
                      ),
                      onTap: () => _applySuggestion(suggestion),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 10),
            _field(_usernameController, 'Kullan\u0131c\u0131 ad\u0131 / E-posta'),
            const SizedBox(height: 10),
            TextField(
              controller: _passwordController,
              obscureText: _obscure,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: '\u015Eifre *',
                labelStyle: const TextStyle(color: Colors.white70),
                filled: true,
                fillColor: const Color(0xFF24242D),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      onPressed: _showPasswordGenerator,
                      icon: const Icon(Icons.auto_fix_high, color: Colors.greenAccent),
                      tooltip: '\u015Eifre \u00FCret',
                    ),
                    IconButton(
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure ? Icons.visibility : Icons.visibility_off,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            _buildStrengthIndicator(),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _category,
              items: passwordCategories
                  .map((cat) => DropdownMenuItem<String>(
                        value: cat,
                        child: Text(cat),
                      ))
                  .toList(growable: false),
              onChanged: (value) {
                if (value == null) return;
                setState(() {
                  _category = value;
                  _categoryManuallyChanged = true;
                });
              },
              decoration: InputDecoration(
                labelText: 'Kategori',
                labelStyle: const TextStyle(color: Colors.white70),
                filled: true,
                fillColor: const Color(0xFF24242D),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 10),
            _field(_notesController, 'Notlar', maxLines: 3),
            const SizedBox(height: 10),
            _field(_urlController, 'URL'),
            const SizedBox(height: 10),
            // TOTP Secret
            TextField(
              controller: _totpController,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: '2FA Secret Key (Opsiyonel)',
                labelStyle: const TextStyle(color: Colors.white70),
                filled: true,
                fillColor: const Color(0xFF24242D),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                suffixIcon: IconButton(
                  onPressed: () {
                    final secret = TotpService.generateSecret();
                    setState(() => _totpController.text = secret);
                  },
                  icon: const Icon(Icons.refresh, color: Colors.white70),
                ),
              ),
            ),
            const SizedBox(height: 14),
            ElevatedButton(
              onPressed: _save,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 50),
                backgroundColor: const Color(0xFF7C4DFF),
              ),
              child: Text(
                isEdit ? 'G\u00FCncelle' : 'Kaydet',
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildStrengthIndicator() {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _passwordController,
      builder: (context, value, _) {
        final password = value.text;
        final score = _passwordStrengthScore(password);
        final color = _strengthColor(score);
        final progress = password.isEmpty ? 0.0 : score / 4.0;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                minHeight: 8,
                value: progress,
                backgroundColor: const Color(0xFF2F2F37),
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                _strengthLabel(score),
                style: TextStyle(color: color, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSuggestionIcon(PlatformSuggestion suggestion) {
    final faviconUrl = 'https://www.google.com/s2/favicons?domain=${suggestion.domain}&sz=64';
    
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Image.network(
        faviconUrl,
        width: 26,
        height: 26,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: const Color(0xFF2C2C38),
              borderRadius: BorderRadius.circular(6),
            ),
            alignment: Alignment.center,
            child: Text(
              suggestion.title.isEmpty ? '?' : suggestion.title[0].toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    int maxLines = 1,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white70),
        filled: true,
        fillColor: const Color(0xFF24242D),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
