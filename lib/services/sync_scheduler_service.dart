import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';

/// Senkronizasyon zamanlayıcı servisi
class SyncSchedulerService {
  static const String _syncEnabledKey = 'sync_scheduler_enabled';
  static const String _syncIntervalKey = 'sync_scheduler_interval';
  static const String _syncHourKey = 'sync_scheduler_hour';
  static const String _syncMinuteKey = 'sync_scheduler_minute';
  static const String _syncDaysKey = 'sync_scheduler_days';
  static const String _lastSyncKey = 'sync_scheduler_last_run';

  // Varsayılan değerler
  static const bool defaultEnabled = false;
  static const int defaultInterval = 60; // dakika
  static const int defaultHour = 3; // Gece 3
  static const int defaultMinute = 0;
  static const List<int> defaultDays = [1, 2, 3, 4, 5, 6, 7]; // Her gün

  /// Zamanlayıcı ayarlarını getir
  static Future<SyncScheduleSettings> getSettings() async {
    final prefs = await SharedPreferences.getInstance();
    
    return SyncScheduleSettings(
      enabled: prefs.getBool(_syncEnabledKey) ?? defaultEnabled,
      intervalMinutes: prefs.getInt(_syncIntervalKey) ?? defaultInterval,
      scheduledHour: prefs.getInt(_syncHourKey) ?? defaultHour,
      scheduledMinute: prefs.getInt(_syncMinuteKey) ?? defaultMinute,
      days: prefs.getStringList(_syncDaysKey)?.map(int.parse).toList() ?? defaultDays,
    );
  }

  /// Zamanlayıcı ayarlarını kaydet
  static Future<void> saveSettings(SyncScheduleSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    
    await prefs.setBool(_syncEnabledKey, settings.enabled);
    await prefs.setInt(_syncIntervalKey, settings.intervalMinutes);
    await prefs.setInt(_syncHourKey, settings.scheduledHour);
    await prefs.setInt(_syncMinuteKey, settings.scheduledMinute);
    await prefs.setStringList(
      _syncDaysKey,
      settings.days.map((d) => d.toString()).toList(),
    );
  }

  /// Son senkronizasyon zamanını kaydet
  static Future<void> updateLastSync() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_lastSyncKey, DateTime.now().millisecondsSinceEpoch);
  }

  /// Son senkronizasyon zamanını getir
  static Future<DateTime?> getLastSync() async {
    final prefs = await SharedPreferences.getInstance();
    final ms = prefs.getInt(_lastSyncKey);
    if (ms == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(ms);
  }

  /// Şimdi senkronizasyon yapılması gerekiyor mu?
  static Future<bool> shouldSyncNow() async {
    final settings = await getSettings();
    
    if (!settings.enabled) return false;
    
    final now = DateTime.now();
    
    // Gün kontrolü
    final currentDay = now.weekday; // 1=Mon, 7=Sun
    if (!settings.days.contains(currentDay)) return false;
    
    // Zaman kontrolü (interval modu)
    if (settings.intervalMinutes > 0) {
      final lastSync = await getLastSync();
      if (lastSync == null) return true;
      
      final diff = now.difference(lastSync).inMinutes;
      return diff >= settings.intervalMinutes;
    }
    
    // Zaman kontrolü (saat modu)
    if (now.hour == settings.scheduledHour && 
        now.minute >= settings.scheduledMinute) {
      final lastSync = await getLastSync();
      if (lastSync == null) return true;
      
      // Bugün zaten senkronize edilmiş mi?
      return lastSync.day != now.day || lastSync.month != now.month;
    }
    
    return false;
  }

  /// Bir sonraki senkronizasyon zamanını hesapla
  static Future<DateTime?> getNextSyncTime() async {
    final settings = await getSettings();
    
    if (!settings.enabled) return null;
    
    final now = DateTime.now();
    
    // Interval modu
    if (settings.intervalMinutes > 0) {
      final lastSync = await getLastSync();
      if (lastSync == null) return now;
      
      return lastSync.add(Duration(minutes: settings.intervalMinutes));
    }
    
    // Saat modu
    var nextSync = DateTime(
      now.year,
      now.month,
      now.day,
      settings.scheduledHour,
      settings.scheduledMinute,
    );
    
    // Bugün saat geçtiyse yarın
    if (nextSync.isBefore(now)) {
      nextSync = nextSync.add(const Duration(days: 1));
    }
    
    // Gün kontrolü - sonraki uygun güne git
    while (!settings.days.contains(nextSync.weekday)) {
      nextSync = nextSync.add(const Duration(days: 1));
    }
    
    return nextSync;
  }

  /// İnsan okunabilir zaman formatı
  static String formatTime(int hour, int minute) {
    final h = hour.toString().padLeft(2, '0');
    final m = minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  /// Gün isimleri
  static const Map<int, String> dayNames = {
    1: 'Pzt',
    2: 'Sal',
    3: 'Çar',
    4: 'Per',
    5: 'Cum',
    6: 'Cmt',
    7: 'Paz',
  };

  /// Günleri formatla
  static String formatDays(List<int> days) {
    if (days.length == 7) return 'Her gün';
    if (days.isEmpty) return 'Hiçbir gün';
    
    final names = days.map((d) => dayNames[d] ?? '?').join(', ');
    return names;
  }
}

/// Senkronizasyon ayarları modeli
class SyncScheduleSettings {
  bool enabled;
  int intervalMinutes; // 0 = saat modu, >0 = interval modu
  int scheduledHour;
  int scheduledMinute;
  List<int> days;

  SyncScheduleSettings({
    this.enabled = false,
    this.intervalMinutes = 60,
    this.scheduledHour = 3,
    this.scheduledMinute = 0,
    this.days = const [1, 2, 3, 4, 5, 6, 7],
  });

  bool get isIntervalMode => intervalMinutes > 0;

  SyncScheduleSettings copyWith({
    bool? enabled,
    int? intervalMinutes,
    int? scheduledHour,
    int? scheduledMinute,
    List<int>? days,
  }) {
    return SyncScheduleSettings(
      enabled: enabled ?? this.enabled,
      intervalMinutes: intervalMinutes ?? this.intervalMinutes,
      scheduledHour: scheduledHour ?? this.scheduledHour,
      scheduledMinute: scheduledMinute ?? this.scheduledMinute,
      days: days ?? List.from(this.days),
    );
  }
}
