import 'package:flutter/material.dart';

import '../models/password_model.dart';
import '../services/import_export_service.dart';

class ImportExportScreen extends StatefulWidget {
  final List<PasswordItem> items;
  final Future<void> Function(List<PasswordItem>) onImport;

  const ImportExportScreen({
    super.key,
    required this.items,
    required this.onImport,
  });

  @override
  State<ImportExportScreen> createState() => _ImportExportScreenState();
}

class _ImportExportScreenState extends State<ImportExportScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isExporting = false;
  bool _isImporting = false;
  String? _statusMessage;
  DateTime? _lastExportAt;

  int get _activeCount => widget.items.where((e) => !e.isDeleted).length;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _exportToJson() async {
    setState(() {
      _isExporting = true;
      _statusMessage = null;
    });

    try {
      final json = await ImportExportService.exportToJson(widget.items);
      await ImportExportService.shareExport(
        json,
        'Tasar�mPass_backup_${DateTime.now().millisecondsSinceEpoch}.json',
      );
      setState(() {
        _lastExportAt = DateTime.now();
        _statusMessage = 'JSON yedegi olusturuldu ve paylasildi.';
      });
    } catch (e) {
      setState(() => _statusMessage = 'Disa aktarim hatasi: $e');
    } finally {
      setState(() => _isExporting = false);
    }
  }

  Future<void> _exportToCsv() async {
    setState(() {
      _isExporting = true;
      _statusMessage = null;
    });

    try {
      final csv = await ImportExportService.exportToCsv(widget.items);
      await ImportExportService.shareExport(
        csv,
        'Tasar�mPass_backup_${DateTime.now().millisecondsSinceEpoch}.csv',
      );
      setState(() {
        _lastExportAt = DateTime.now();
        _statusMessage = 'CSV yedegi olusturuldu ve paylasildi.';
      });
    } catch (e) {
      setState(() => _statusMessage = 'Disa aktarim hatasi: $e');
    } finally {
      setState(() => _isExporting = false);
    }
  }

  Future<void> _showImportDialog() async {
    final controller = TextEditingController();
    ImportFormat format = ImportFormat.json;

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A20),
        title: const Text('Ice Aktar', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            StatefulBuilder(
              builder: (context, setState) => Column(
                children: [
                  SegmentedButton<ImportFormat>(
                    segments: const [
                      ButtonSegment(
                        value: ImportFormat.json,
                        label: Text('JSON'),
                        icon: Icon(Icons.code),
                      ),
                      ButtonSegment(
                        value: ImportFormat.csv,
                        label: Text('CSV'),
                        icon: Icon(Icons.table_chart),
                      ),
                      ButtonSegment(
                        value: ImportFormat.chrome,
                        label: Text('Chrome'),
                        icon: Icon(Icons.web),
                      ),
                    ],
                    selected: <ImportFormat>{format},
                    onSelectionChanged: (value) {
                      setState(() => format = value.first);
                    },
                  ),
                  const SizedBox(height: 14),
                ],
              ),
            ),
            TextField(
              controller: controller,
              maxLines: 10,
              style: const TextStyle(color: Colors.white, fontSize: 12),
              decoration: InputDecoration(
                hintText: 'JSON/CSV verisini buraya yapistirin...',
                hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.45)),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.05),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Iptal'),
          ),
          ElevatedButton(
            onPressed: () => _importData(controller.text, format),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF7C4DFF),
            ),
            child: const Text('Aktar'),
          ),
        ],
      ),
    );
  }

  Future<void> _importData(String data, ImportFormat format) async {
    Navigator.pop(context);

    setState(() {
      _isImporting = true;
      _statusMessage = null;
    });

    try {
      List<PasswordItem> imported;

      switch (format) {
        case ImportFormat.json:
          imported = await ImportExportService.importFromJson(data);
          break;
        case ImportFormat.csv:
          imported = await ImportExportService.importFromCsv(data);
          break;
        case ImportFormat.chrome:
          imported = await ImportExportService.importFromChromeCsv(data);
          break;
      }

      final validation =
          ImportExportService.validateImport(imported, widget.items);

      if (validation.unique == 0) {
        setState(() => _statusMessage = 'Yeni kayit bulunamadi.');
        return;
      }

      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: const Color(0xFF1A1A20),
          title: const Text('Onay', style: TextStyle(color: Colors.white)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${validation.total} kayit bulundu',
                style: const TextStyle(color: Colors.white),
              ),
              if (validation.duplicates > 0)
                Text(
                  '${validation.duplicates} kayit zaten var (atlanacak)',
                  style: TextStyle(color: Colors.orangeAccent.withValues(alpha: 0.85)),
                ),
              const SizedBox(height: 8),
              Text(
                '${validation.unique} yeni kayit eklenecek. Onayliyor musunuz?',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.8)),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Iptal'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
              child: const Text('Evet'),
            ),
          ],
        ),
      );

      if (confirmed == true) {
        await widget.onImport(validation.uniqueItems);
        setState(() => _statusMessage = '${validation.unique} yeni kayit eklendi.');
      }
    } catch (e) {
      setState(() => _statusMessage = 'Ice aktarim hatasi: $e');
    } finally {
      setState(() => _isImporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E0E11),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0E0E11),
        elevation: 0,
        title: const Text('Yedekleme Merkezi', style: TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFF7C4DFF),
          labelColor: const Color(0xFF7C4DFF),
          unselectedLabelColor: Colors.white54,
          tabs: const [
            Tab(icon: Icon(Icons.save_alt), text: 'Disa Aktar'),
            Tab(icon: Icon(Icons.move_to_inbox), text: 'Ice Aktar'),
            Tab(icon: Icon(Icons.tips_and_updates), text: 'Rehber'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildExportTab(),
          _buildImportTab(),
          _buildGuideTab(),
        ],
      ),
    );
  }

  Widget _buildOverviewCard() {
    final exportText = _lastExportAt == null
        ? 'Henuz export yapilmadi'
        : _lastExportAt!.toLocal().toString().split('.').first;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A20),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF7C4DFF).withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.inventory_2_outlined, color: Color(0xFF7C4DFF)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Aktif kayit: $_activeCount',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  'Son export: $exportText',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.65),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExportTab() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildOverviewCard(),
          const SizedBox(height: 16),
          const Text(
            'Disa Aktar',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Tum aktif sifrelerini JSON veya CSV olarak yedekleyebilirsin.',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.65)),
          ),
          const SizedBox(height: 20),
          _buildActionCard(
            icon: Icons.code,
            title: 'JSON Yedek',
            subtitle: 'Tavsiye edilen format (tam yedek)',
            onTap: _isExporting ? null : _exportToJson,
            color: Colors.blueAccent,
          ),
          const SizedBox(height: 12),
          _buildActionCard(
            icon: Icons.table_chart,
            title: 'CSV Yedek',
            subtitle: 'Excel ve tablo uygulamalari icin',
            onTap: _isExporting ? null : _exportToCsv,
            color: Colors.greenAccent,
          ),
          const SizedBox(height: 14),
          _buildStatusBox(),
          const Spacer(),
          _buildWarningBox(
            'Disa aktarilan dosyalar sifrelenmemis olabilir. '
            'Dosyalari guvenli bir klasorde saklayin.',
          ),
        ],
      ),
    );
  }

  Widget _buildImportTab() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildOverviewCard(),
          const SizedBox(height: 16),
          const Text(
            'Ice Aktar',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'JSON, CSV ve Chrome CSV formatlarini destekler.',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.65)),
          ),
          const SizedBox(height: 20),
          _buildActionCard(
            icon: Icons.cloud_upload_outlined,
            title: 'Veri Yapistir ve Aktar',
            subtitle: 'Format secimi ve duplicate filtreleme ile aktarim',
            onTap: _isImporting ? null : _showImportDialog,
            color: const Color(0xFF7C4DFF),
          ),
          const SizedBox(height: 14),
          _buildStatusBox(),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Desteklenen kaynaklar',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Text(
                  '- Tasar�mPass JSON\n- Genel CSV\n- Chrome Password CSV',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGuideTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildOverviewCard(),
        const SizedBox(height: 16),
        const Text(
          'Yedekleme Stratejisi',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        _buildGuideStep('1. Haftada en az 1 kere JSON yedek alin.'),
        _buildGuideStep('2. Yedegi telefon disinda bir bulut klasorune koyun.'),
        _buildGuideStep('3. Yedek dosyasina tarih ekleyin.'),
        _buildGuideStep('4. Eski yedekleri periyodik temizleyin.'),
        const SizedBox(height: 16),
        _buildWarningBox(
          'Ayni yedegi birden fazla yerde tutmak veri kaybi riskini azaltir.',
        ),
      ],
    );
  }

  Widget _buildActionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback? onTap,
    required Color color,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.62),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios,
              size: 14,
              color: Colors.white.withValues(alpha: 0.35),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBox() {
    if (_statusMessage == null) return const SizedBox.shrink();

    final isError = _statusMessage!.toLowerCase().contains('hata');
    final color = isError ? Colors.redAccent : Colors.greenAccent;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(isError ? Icons.error_outline : Icons.check_circle, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _statusMessage!,
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGuideStep(String text) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.check_circle_outline, size: 18, color: Color(0xFF7C4DFF)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.85)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWarningBox(String text) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.amber.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.amber.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber, color: Colors.amber.withValues(alpha: 0.85)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: Colors.amber.withValues(alpha: 0.9),
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum ImportFormat { json, csv, chrome }
