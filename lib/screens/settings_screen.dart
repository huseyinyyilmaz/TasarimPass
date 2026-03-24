import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/master_key_service.dart';
import '../services/device_service.dart';
import '../services/password_generator_service.dart';
import '../services/autofill_bridge_service.dart';
import '../services/sync_scheduler_service.dart';
import 'setup_wizard_screen.dart';

class SettingsScreen extends StatefulWidget {
  final VoidCallback onLogout;
  final VoidCallback onReset;

  const SettingsScreen({
    super.key,
    required this.onLogout,
    required this.onReset,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _rememberMe = true;
  bool _autoLock = true;
  bool _autofillSupported = false;
  bool _autofillEnabled = false;
  
  // Senkronizasyon ayarlar�
  SyncScheduleSettings _syncSettings = SyncScheduleSettings();
  DateTime? _nextSyncTime;
  
  final PasswordGeneratorSettings _generatorSettings =
      PasswordGeneratorSettings();

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _checkAutofillStatus();
  }
  
  Future<void> _checkAutofillStatus() async {
    if (!Platform.isAndroid) return;
    final supported = AutofillBridgeService.isSupported;
    final enabled = await AutofillBridgeService.isAutofillEnabled();
    setState(() {
      _autofillSupported = supported;
      _autofillEnabled = enabled;
    });
  }

  Future<void> _loadSettings() async {
    final rememberMe = await MasterKeyService.isRememberMeEnabled();
    final syncSettings = await SyncSchedulerService.getSettings();
    final nextSync = await SyncSchedulerService.getNextSyncTime();
    setState(() {
      _rememberMe = rememberMe;
      _syncSettings = syncSettings;
      _nextSyncTime = nextSync;
    });
  }

  Future<void> _changeMasterPassword() async {
    final isConfigured = await MasterKeyService.isConfigured();
    if (!mounted) return;
    final oldController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A20),
        title: const Text('\u015Eifre De\u011Fi\u015Ftir', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isConfigured) ...[
              _buildPasswordField(oldController, 'Mevcut \u015Eifre'),
              const SizedBox(height: 12),
            ] else ...[
              Text(
                'Bu cihazda hen\u00FCz ana \u015Fifre ayarl\u0131 de\u011Fil. '
                'A\u015Fa\u011F\u0131ya yeni ana \u015Fifrenizi girin.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.72),
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 12),
            ],
            _buildPasswordField(newController, 'Yeni \u015Eifre'),
            const SizedBox(height: 12),
            _buildPasswordField(confirmController, 'Yeni \u015Eifre Tekrar'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            style: TextButton.styleFrom(foregroundColor: Colors.white70),
            child: const Text('\u0130ptal', style: TextStyle(color: Colors.white70)),
          ),
          ElevatedButton(
            onPressed: () async {
              if (isConfigured && oldController.text.isEmpty) {
                _showError('L\u00FCtfen mevcut \u015Fifreyi girin');
                return;
              }
              if (newController.text != confirmController.text) {
                _showError('\u015Eifreler e\u015Fle\u015Fmiyor');
                return;
              }
              if (newController.text.length < 8) {
                _showError('Yeni \u015Eifre en az 8 karakter olmal\u0131');
                return;
              }

              final success = isConfigured
                  ? await MasterKeyService.changePassword(
                      oldPassword: oldController.text,
                      newPassword: newController.text,
                    )
                  : await MasterKeyService.setup(newController.text);

              if (success) {
                if (!context.mounted) return;
                Navigator.pop(context);
                _showSuccess(
                  isConfigured
                      ? '\u015Eifre ba\u015Far\u0131yla de\u011Fi\u015Ftirildi'
                      : 'Ana \u015Fifre ba\u015Far\u0131yla ayarland\u0131',
                );
              } else {
                _showError(
                  isConfigured
                      ? 'Mevcut \u015Fifre yanl\u0131\u015F'
                      : 'Ana \u015Fifre ayarlanamad\u0131',
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF7C4DFF),
              foregroundColor: Colors.white,
            ),
            child: Text(
              isConfigured ? 'De\u011Fi\u015Ftir' : 'Ayarla',
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showPasswordGeneratorSettings() async {
    await showModalBottomSheet(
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
                '\u015Eifre \u00DCretici Ayarlar\u0131',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Uzunluk: ${_generatorSettings.length}',
                style: const TextStyle(color: Colors.white),
              ),
              Slider(
                value: _generatorSettings.length.toDouble(),
                min: 8,
                max: 64,
                divisions: 56,
                activeColor: const Color(0xFF7C4DFF),
                onChanged: (value) {
                  setState(() {
                    _generatorSettings.length = value.round();
                  });
                },
              ),
              _buildSwitch(
                'B\u00FCy\u00FCk Harf (A-Z)',
                _generatorSettings.includeUppercase,
                (v) => setState(() => _generatorSettings.includeUppercase = v),
              ),
              _buildSwitch(
                'K\u00FC\u00E7\u00FCk Harf (a-z)',
                _generatorSettings.includeLowercase,
                (v) => setState(() => _generatorSettings.includeLowercase = v),
              ),
              _buildSwitch(
                'Rakam (0-9)',
                _generatorSettings.includeNumbers,
                (v) => setState(() => _generatorSettings.includeNumbers = v),
              ),
              _buildSwitch(
                '\u00D6zel Karakter (!@#\$%)',
                _generatorSettings.includeSpecial,
                (v) => setState(() => _generatorSettings.includeSpecial = v),
              ),
              _buildSwitch(
                'Belirsiz Karakterleri Hari\u00E7 Tut (il1Lo0O)',
                _generatorSettings.excludeAmbiguous,
                (v) => setState(() => _generatorSettings.excludeAmbiguous = v),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSwitch(String title, bool value, ValueChanged<bool> onChanged) {
    return SwitchListTile(
      title: Text(title, style: const TextStyle(color: Colors.white)),
      value: value,
      onChanged: onChanged,
      activeThumbColor: const Color(0xFF7C4DFF),
    );
  }

  Future<void> _showDeviceInfo() async {
    final deviceId = await DeviceService.getDeviceId();
    final deviceName = await DeviceService.getDeviceName();
    final isRegistered = await DeviceService.isDeviceRegistered();

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A20),
        title: const Text('Cihaz Bilgisi', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildInfoRow('Cihaz Ad\u0131', deviceName),
            const SizedBox(height: 8),
            _buildInfoRow('Cihaz ID', '${deviceId.substring(0, 8)}...'),
            const SizedBox(height: 8),
            _buildInfoRow(
              'E\u015Fle\u015Ftirme',
              isRegistered ? 'Aktif' : 'Pasif',
            ),
            const SizedBox(height: 12),
            Text(
              isRegistered
                  ? 'Bu cihaz kasan\u0131zla e\u015Fle\u015Fmi\u015F durumda.'
                  : 'Bu cihaz sadece yerel modda. Normal kullan\u0131m devam eder. '
                        '\u0130sterseniz a\u015Fa\u011F\u0131dan e\u015Fle\u015Ftirebilirsiniz.',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.72),
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ],
        ),
        actions: [
          if (!isRegistered)
            TextButton(
              onPressed: () async {
                await DeviceService.markDeviceAsRegistered();
                if (!context.mounted) return;
                Navigator.pop(context);
                _showSuccess('Cihaz bu kasayla e\u015Fle\u015Ftirildi.');
              },
              child: const Text('E\u015Fle\u015Ftir'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Kapat'),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.6))),
        Text(value, style: const TextStyle(color: Colors.white)),
      ],
    );
  }

  Future<void> _confirmReset() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A20),
        title: const Text('\u26A0\uFE0F T\u00FCm Verileri S\u0131f\u0131rla',
            style: TextStyle(color: Colors.redAccent)),
        content: const Text(
          'T\u00DCM \u015Fifreleriniz ve ayarlar\u0131n\u0131z kal\u0131c\u0131 olarak silinecek!\n\nBu i\u015Flem geri al\u0131namaz.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('\u0130ptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('S\u0131f\u0131rla', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await MasterKeyService.resetAll();
      await DeviceService.resetDevice();
      widget.onReset();
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.redAccent,
      ),
    );
  }

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
      ),
    );
  }

  Widget _buildPasswordField(TextEditingController controller, String hint) {
    return TextField(
      controller: controller,
      obscureText: true,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
        filled: true,
        fillColor: const Color(0xFF24242D),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E0E11),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0E0E11),
        elevation: 0,
        title: const Text('Ayarlar', style: TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: ListView(
        children: [
          _buildSection('G\u00FCvenlik'),
          _buildTile(
            icon: Icons.lock_outline,
            title: 'Ana \u015Eifreyi De\u011Fi\u015Ftir',
            onTap: _changeMasterPassword,
          ),
          SwitchListTile(
            secondary: const Icon(Icons.fingerprint, color: Colors.white70),
            title: const Text('Beni Hat\u0131rla', style: TextStyle(color: Colors.white)),
            subtitle: Text(
              'Uygulama kapat\u0131ld\u0131\u011F\u0131nda oturumu a\u00E7\u0131k tut',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 12),
            ),
            value: _rememberMe,
            onChanged: (v) async {
              await MasterKeyService.setRememberMe(v);
              setState(() => _rememberMe = v);
            },
            activeThumbColor: const Color(0xFF7C4DFF),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.timer_outlined, color: Colors.white70),
            title: const Text('Otomatik Kilit', style: TextStyle(color: Colors.white)),
            subtitle: Text(
              'Belirli s\u00FCre sonra kasay\u0131 kilitle',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 12),
            ),
            value: _autoLock,
            onChanged: (v) => setState(() => _autoLock = v),
            activeThumbColor: const Color(0xFF7C4DFF),
          ),
          
          _buildSection('Otomatik Doldurma'),
          if (_autofillSupported) ...[
            ListTile(
              leading: Icon(
                _autofillEnabled ? Icons.auto_fix_high : Icons.auto_fix_high_outlined,
                color: _autofillEnabled ? const Color(0xFF7C4DFF) : Colors.white70,
              ),
              title: Text(
                'Autofill Servisi',
                style: TextStyle(
                  color: _autofillEnabled ? Colors.white : Colors.white70,
                ),
              ),
              subtitle: Text(
                _autofillEnabled 
                    ? 'Di\u011Fer uygulamalarda \u015Fifre doldurma aktif'
                    : 'Aktif etmek i\u00e7in t\u0131klay\u0131n',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.6), 
                  fontSize: 12,
                ),
              ),
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _autofillEnabled 
                      ? Colors.green.withValues(alpha: 0.2) 
                      : Colors.orange.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  _autofillEnabled ? 'Aktif' : 'Pasif',
                  style: TextStyle(
                    color: _autofillEnabled ? Colors.greenAccent : Colors.orangeAccent,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              onTap: () async {
                await AutofillBridgeService.openAutofillSettings();
                // Ayarlardan d\u00f6n\u00fc\u015f\u00fcnce kontrol et
                await Future.delayed(const Duration(seconds: 2));
                await _checkAutofillStatus();
              },
            ),
          ] else ...[
            ListTile(
              leading: const Icon(Icons.auto_fix_high_outlined, color: Colors.white38),
              title: Text(
                'Autofill Servisi',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
              ),
              subtitle: Text(
                'Sadece Android cihazlarda kullan\u0131labilir',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.4), 
                  fontSize: 12,
                ),
              ),
            ),
          ],
          
          _buildSection('\u015Eifre \u00DCretici'),
          _buildTile(
            icon: Icons.password,
            title: '\u015Eifre \u00DCretici Ayarlar\u0131',
            subtitle: 'Varsay\u0131lan uzunluk ve karakter seti',
            onTap: _showPasswordGeneratorSettings,
          ),
          
          _buildSection('Sunucu'),
          _buildTile(
            icon: Icons.dns_outlined,
            title: 'Sunucu Kurulumu',
            subtitle: 'Kurulum sihirbazını tekrar çalıştır',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const SetupWizardScreen(),
                ),
              );
            },
          ),
          _buildTile(
            icon: Icons.code,
            title: 'GitHub - Sunucu Kodları',
            subtitle: 'github.com/tasarimmkurdu/Tasar-mPass',
            onTap: () async {
              const url = 'https://github.com/tasarimmkurdu/Tasar-mPass';
              await Clipboard.setData(const ClipboardData(text: url));
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('GitHub linki kopyalandı')),
                );
              }
            },
          ),
          _buildTile(
            icon: Icons.settings_ethernet,
            title: 'Sunucu Bağlantı Ayarları',
            subtitle: 'IP adresi ve port yapılandırması',
            onTap: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  backgroundColor: const Color(0xFF1A1A20),
                  title: const Text('Sunucu Ayarları', style: TextStyle(color: Colors.white)),
                  content: const Text(
                    'Tam kurulum sihirbazı için "Sunucu Kurulumu" seçeneğini kullanın.',
                    style: TextStyle(color: Colors.white70),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Tamam'),
                    ),
                  ],
                ),
              );
            },
          ),
          
          _buildSection('Senkronizasyon'),
          _buildSyncSettingsTile(),
          
          _buildSection('Veri'),
          _buildTile(
            icon: Icons.devices,
            title: 'Cihaz Bilgisi',
            onTap: _showDeviceInfo,
          ),
          
          _buildSection('Hesap'),
          _buildTile(
            icon: Icons.delete_forever,
            title: 'T\u00FCm Verileri S\u0131f\u0131rla',
            textColor: Colors.redAccent,
            onTap: _confirmReset,
          ),
          
          const SizedBox(height: 32),
          Center(
            child: Text(
              'Tasar\u0131mPass v2.0',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.4),
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildSection(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          color: Color(0xFF7C4DFF),
          fontSize: 12,
          fontWeight: FontWeight.bold,
          letterSpacing: 1,
        ),
      ),
    );
  }

  Widget _buildTile({
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
    Color? textColor,
  }) {
    return ListTile(
      leading: Icon(icon, color: textColor ?? Colors.white70),
      title: Text(title, style: TextStyle(color: textColor ?? Colors.white)),
      subtitle: subtitle != null
          ? Text(subtitle, style: TextStyle(color: Colors.white.withValues(alpha: 0.6)))
          : null,
      trailing: Icon(Icons.chevron_right, color: Colors.white.withValues(alpha: 0.3)),
      onTap: onTap,
    );
  }

  Widget _buildSyncSettingsTile() {
    final isEnabled = _syncSettings.enabled;
    String subtitle;
    
    if (!isEnabled) {
      subtitle = 'Otomatik senkronizasyon kapal\u0131';
    } else if (_syncSettings.isIntervalMode) {
      subtitle = 'Her ${_syncSettings.intervalMinutes} dakikada bir';
    } else {
      subtitle = 'Her g\u00fcn saat ${SyncSchedulerService.formatTime(_syncSettings.scheduledHour, _syncSettings.scheduledMinute)}';
    }
    
    if (isEnabled && _nextSyncTime != null) {
      final next = '${_nextSyncTime!.hour.toString().padLeft(2, '0')}:${_nextSyncTime!.minute.toString().padLeft(2, '0')}';
      subtitle += ' (S\u0131radaki: $next)';
    }

    return ListTile(
      leading: Icon(
        Icons.sync,
        color: isEnabled ? const Color(0xFF7C4DFF) : Colors.white70,
      ),
      title: Text(
        'Otomatik Senkronizasyon',
        style: TextStyle(
          color: isEnabled ? Colors.white : Colors.white70,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.6),
          fontSize: 12,
        ),
      ),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isEnabled
              ? Colors.green.withValues(alpha: 0.2)
              : Colors.orange.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          isEnabled ? 'Aktif' : 'Pasif',
          style: TextStyle(
            color: isEnabled ? Colors.greenAccent : Colors.orangeAccent,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      onTap: _showSyncSettingsDialog,
    );
  }

  Future<void> _showSyncSettingsDialog() async {
    final tempSettings = _syncSettings.copyWith();
    
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1A1A20),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Senkronizasyon Ayarlar\u0131',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),
              
              // Aktif/Pasif switch
              SwitchListTile(
                title: const Text(
                  'Otomatik Senkronizasyon',
                  style: TextStyle(color: Colors.white),
                ),
                subtitle: Text(
                  'Belirlenen zamanlarda otomatik senkronize et',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.6),
                    fontSize: 12,
                  ),
                ),
                value: tempSettings.enabled,
                onChanged: (v) => setModalState(() => tempSettings.enabled = v),
                activeThumbColor: const Color(0xFF7C4DFF),
              ),
              
              if (tempSettings.enabled) ...[
                const Divider(color: Color(0xFF2C2C38)),
                
                // Mod se�imi
                const Text(
                  'Senkronizasyon Modu',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(
                      value: 0,
                      label: Text('Interval'),
                      icon: Icon(Icons.timer),
                    ),
                    ButtonSegment(
                      value: 1,
                      label: Text('Saat'),
                      icon: Icon(Icons.schedule),
                    ),
                  ],
                  selected: {tempSettings.isIntervalMode ? 0 : 1},
                  onSelectionChanged: (v) {
                    setModalState(() {
                      if (v.first == 0) {
                        tempSettings.intervalMinutes = 60;
                      } else {
                        tempSettings.intervalMinutes = 0;
                        tempSettings.scheduledHour = 3;
                        tempSettings.scheduledMinute = 0;
                      }
                    });
                  },
                ),
                
                const SizedBox(height: 20),
                
                if (tempSettings.isIntervalMode) ...[
                  // Interval ayar�
                  Text(
                    'Interval: ${tempSettings.intervalMinutes} dakika',
                    style: const TextStyle(color: Colors.white),
                  ),
                  Slider(
                    value: tempSettings.intervalMinutes.toDouble(),
                    min: 5,
                    max: 240,
                    divisions: 47,
                    activeColor: const Color(0xFF7C4DFF),
                    label: '${tempSettings.intervalMinutes} dk',
                    onChanged: (v) => setModalState(
                      () => tempSettings.intervalMinutes = v.round(),
                    ),
                  ),
                ] else ...[
                  // Saat ayar�
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Saat',
                              style: TextStyle(color: Colors.white70),
                            ),
                            DropdownButton<int>(
                              value: tempSettings.scheduledHour,
                              dropdownColor: const Color(0xFF24242D),
                              style: const TextStyle(color: Colors.white),
                              isExpanded: true,
                              items: List.generate(24, (i) => i)
                                  .map((h) => DropdownMenuItem(
                                        value: h,
                                        child: Text(h.toString().padLeft(2, '0')),
                                      ))
                                  .toList(),
                              onChanged: (v) => setModalState(
                                () => tempSettings.scheduledHour = v!,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Dakika',
                              style: TextStyle(color: Colors.white70),
                            ),
                            DropdownButton<int>(
                              value: tempSettings.scheduledMinute,
                              dropdownColor: const Color(0xFF24242D),
                              style: const TextStyle(color: Colors.white),
                              isExpanded: true,
                              items: [0, 15, 30, 45]
                                  .map((m) => DropdownMenuItem(
                                        value: m,
                                        child: Text(m.toString().padLeft(2, '0')),
                                      ))
                                  .toList(),
                              onChanged: (v) => setModalState(
                                () => tempSettings.scheduledMinute = v!,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
                
                const SizedBox(height: 20),
                
                // G�n se�imi
                const Text(
                  'Senkronizasyon G\u00fcnleri',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: SyncSchedulerService.dayNames.entries.map((entry) {
                    final isSelected = tempSettings.days.contains(entry.key);
                    return FilterChip(
                      label: Text(entry.value),
                      selected: isSelected,
                      onSelected: (v) {
                        setModalState(() {
                          if (v) {
                            tempSettings.days.add(entry.key);
                          } else {
                            tempSettings.days.remove(entry.key);
                          }
                          tempSettings.days.sort();
                        });
                      },
                      selectedColor: const Color(0xFF7C4DFF),
                      checkmarkColor: Colors.white,
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : Colors.white70,
                      ),
                    );
                  }).toList(),
                ),
              ],
              
              const SizedBox(height: 30),
              
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    await SyncSchedulerService.saveSettings(tempSettings);
                    if (mounted) {
                      setState(() {
                        _syncSettings = tempSettings;
                      });
                      Navigator.pop(context);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF7C4DFF),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: const Text(
                    'Kaydet',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    
    // Kaydedilen ayarlara g�re sonraki senkronizasyon zaman�n� g�ncelle
    final next = await SyncSchedulerService.getNextSyncTime();
    setState(() => _nextSyncTime = next);
  }
}



