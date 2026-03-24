import 'package:flutter/material.dart';

import '../models/password_model.dart';
import '../services/security_analyzer.dart';

class SecurityReportScreen extends StatelessWidget {
  final List<PasswordItem> items;

  const SecurityReportScreen({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    final report = SecurityAnalyzer.analyzePasswords(items);

    return Scaffold(
      backgroundColor: const Color(0xFF0E0E11),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0E0E11),
        elevation: 0,
        title: const Text('Güvenlik Raporu', style: TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: report.totalPasswords == 0
          ? Center(
              child: Text(
                'Analiz için aktif şifre bulunamadı.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontSize: 15,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _buildScoreCard(report),
                const SizedBox(height: 24),
                _buildStatsGrid(report),
                const SizedBox(height: 24),
                if (report.weakItems.isNotEmpty) ...[
                  _buildSectionTitle('Zayıf Şifreler (${report.weakItems.length})'),
                  const SizedBox(height: 12),
                  ...report.weakItems.map(_buildWeakItemCard),
                  const SizedBox(height: 24),
                ],
                if (report.duplicateItems.isNotEmpty) ...[
                  _buildSectionTitle('Tekrar Eden Şifreler'),
                  const SizedBox(height: 12),
                  ..._buildDuplicateGroups(report),
                  const SizedBox(height: 24),
                ],
                _buildCategoryDistribution(report),
              ],
            ),
    );
  }

  Widget _buildScoreCard(PasswordSecurityReport report) {
    final level = SecurityAnalyzer.getSecurityLevel(report.securityScore);

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(level.color).withValues(alpha: 0.3),
            Color(level.color).withValues(alpha: 0.1),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Color(level.color).withValues(alpha: 0.5)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.shield_outlined, color: Color(level.color), size: 40),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Güvenlik Skoru',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7),
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    '${report.securityScore}/100',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 36,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Color(level.color).withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              level.label,
              style: TextStyle(
                color: Color(level.color),
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsGrid(PasswordSecurityReport report) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final childAspectRatio = width < 360 ? 1.15 : (width < 420 ? 1.25 : 1.45);
        return GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: childAspectRatio,
          children: [
            _buildStatCard(
              icon: Icons.password,
              value: '${report.totalPasswords}',
              label: 'Toplam',
              color: Colors.blueAccent,
            ),
            _buildStatCard(
              icon: Icons.warning_amber,
              value: '${report.weakPasswords}',
              label: 'Zayıf',
              color: report.weakPasswords > 0 ? Colors.orangeAccent : Colors.greenAccent,
            ),
            _buildStatCard(
              icon: Icons.copy,
              value: '${_duplicateGroupCount(report)}',
              label: 'Tekrar Grubu',
              color:
                  report.duplicatePasswords > 0 ? Colors.orangeAccent : Colors.greenAccent,
            ),
            _buildStatCard(
              icon: Icons.schedule,
              value: '${report.oldPasswords}',
              label: '90+ Gün',
              color: report.oldPasswords > 0 ? Colors.amber : Colors.greenAccent,
            ),
          ],
        );
      },
    );
  }

  int _duplicateGroupCount(PasswordSecurityReport report) {
    final groups = <String, int>{};
    for (final item in report.duplicateItems) {
      groups[item.password] = (groups[item.password] ?? 0) + 1;
    }
    return groups.values.where((count) => count > 1).length;
  }

  Widget _buildStatCard({
    required IconData icon,
    required String value,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.6),
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 18,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  Widget _buildWeakItemCard(PasswordItem item) {
    final strength = SecurityAnalyzer.calculateStrength(item.password);
    final tips = SecurityAnalyzer.getPasswordTips(item.password);
    final crackTime = SecurityAnalyzer.estimateCrackTime(item.password);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.redAccent.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.warning_amber, color: Colors.redAccent.withValues(alpha: 0.85)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '%$strength',
                  style: const TextStyle(
                    color: Colors.redAccent,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Kırılma tahmini: $crackTime',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.65),
              fontSize: 12,
            ),
          ),
          if (tips.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...tips.map(
              (tip) => Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.lightbulb_outline,
                      color: Colors.amber.withValues(alpha: 0.85),
                      size: 14,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        tip,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.75),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildDuplicateGroups(PasswordSecurityReport report) {
    final groups = <String, List<PasswordItem>>{};
    for (final item in report.duplicateItems) {
      groups.putIfAbsent(item.password, () => <PasswordItem>[]).add(item);
    }

    return groups.entries.where((entry) => entry.value.length > 1).map((entry) {
      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.orangeAccent.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.orangeAccent.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.copy, color: Colors.orangeAccent.withValues(alpha: 0.85)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${entry.value.length} kayıtta aynı şifre kullanılıyor',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...entry.value.map(
              (item) => Padding(
                padding: const EdgeInsets.only(left: 30, top: 4),
                child: Text(
                  '- ${item.title}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.75),
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }).toList(growable: false);
  }

  Widget _buildCategoryDistribution(PasswordSecurityReport report) {
    if (report.categoryCounts.isEmpty || report.totalPasswords == 0) {
      return const SizedBox.shrink();
    }

    final entries = report.categoryCounts.entries.toList(growable: false)
      ..sort((a, b) => b.value.compareTo(a.value));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('Kategori Dağılımı'),
        const SizedBox(height: 12),
        ...entries.map((entry) {
          final ratio = (entry.value / report.totalPasswords).clamp(0, 1).toDouble();
          final percentage = (ratio * 100).round();
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                SizedBox(
                  width: 105,
                  child: Text(
                    entry.key,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 14,
                    ),
                  ),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: ratio,
                      backgroundColor: Colors.white.withValues(alpha: 0.1),
                      valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF7C4DFF)),
                      minHeight: 8,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 36,
                  child: Text(
                    '$percentage%',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.65),
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}
