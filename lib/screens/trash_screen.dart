import 'dart:async';

import 'package:flutter/material.dart';

import '../models/password_model.dart';

class TrashScreen extends StatefulWidget {
  final List<PasswordItem> items;
  final Duration retention;
  final Future<void> Function(PasswordItem item) onRestore;
  final Future<void> Function(PasswordItem item) onDeletePermanently;

  const TrashScreen({
    super.key,
    required this.items,
    required this.retention,
    required this.onRestore,
    required this.onDeletePermanently,
  });

  @override
  State<TrashScreen> createState() => _TrashScreenState();
}

class _TrashScreenState extends State<TrashScreen> {
  late List<PasswordItem> _items;
  final Set<String> _busyIds = <String>{};
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _items = List<PasswordItem>.from(widget.items)
      ..sort((a, b) {
        final aTime = a.deletedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime = b.deletedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Duration _remaining(PasswordItem item) {
    final deletedAt = item.deletedAt ?? DateTime.now();
    final deadline = deletedAt.add(widget.retention);
    return deadline.difference(DateTime.now());
  }

  Color _countdownColor(Duration remaining) {
    if (remaining <= Duration.zero) return Colors.redAccent;
    if (remaining > const Duration(days: 3)) return Colors.greenAccent;
    if (remaining > const Duration(days: 1)) return Colors.amber;
    return Colors.redAccent;
  }

  String _countdownText(Duration remaining) {
    if (remaining <= Duration.zero) return 'Suresi doldu';
    final days = remaining.inDays;
    final hours = remaining.inHours.remainder(24).toString().padLeft(2, '0');
    final minutes =
        remaining.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds =
        remaining.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$days Gun $hours:$minutes:$seconds';
  }

  Future<void> _restore(PasswordItem item) async {
    setState(() => _busyIds.add(item.localId));
    try {
      await widget.onRestore(item);
      if (!mounted) return;
      setState(() {
        _items.removeWhere((e) => e.localId == item.localId);
      });
    } finally {
      if (mounted) {
        setState(() => _busyIds.remove(item.localId));
      }
    }
  }

  Future<void> _deletePermanently(PasswordItem item) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A20),
        title: const Text(
          'Kalici Sil',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'Bu kayit geri alinamaz. Kalici olarak silinsin mi?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Iptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Sil'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _busyIds.add(item.localId));
    try {
      await widget.onDeletePermanently(item);
      if (!mounted) return;
      setState(() {
        _items.removeWhere((e) => e.localId == item.localId);
      });
    } finally {
      if (mounted) {
        setState(() => _busyIds.remove(item.localId));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E0E11),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0E0E11),
        elevation: 0,
        title: const Text(
          'Geri Donusum Kutusu',
          style: TextStyle(color: Colors.white),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _items.isEmpty
          ? Center(
              child: Text(
                'Geri donusum kutusu bos',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.65),
                  fontSize: 16,
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final item = _items[index];
                final busy = _busyIds.contains(item.localId);
                final remaining = _remaining(item);
                final countdownColor = _countdownColor(remaining);
                final deletedAt = item.deletedAt;

                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A1A20),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: countdownColor.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.delete_outline,
                            color: Colors.white70,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              item.title.isEmpty ? 'Basliksiz Kayit' : item.title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _countdownText(remaining),
                        style: TextStyle(
                          color: countdownColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      if (deletedAt != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Silinme zamani: ${deletedAt.toLocal().toString().split('.').first}',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.55),
                            fontSize: 12,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: busy ? null : () => _restore(item),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(
                                  color: Colors.greenAccent.withValues(alpha: 0.6),
                                ),
                              ),
                              icon: const Icon(Icons.restore),
                              label: const Text('Geri Yukle'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: busy
                                  ? null
                                  : () => _deletePermanently(item),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(
                                  color: Colors.redAccent.withValues(alpha: 0.6),
                                ),
                              ),
                              icon: const Icon(Icons.delete_forever),
                              label: const Text('Kalici Sil'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
