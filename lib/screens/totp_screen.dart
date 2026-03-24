import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/password_model.dart';
import '../services/totp_service.dart';

class TotpScreen extends StatefulWidget {
  final PasswordItem item;
  final Function(PasswordItem) onUpdate;

  const TotpScreen({
    super.key,
    required this.item,
    required this.onUpdate,
  });

  @override
  State<TotpScreen> createState() => _TotpScreenState();
}

class _TotpScreenState extends State<TotpScreen> {
  String? _currentCode;
  int _remainingSeconds = 30;
  Timer? _timer;
  bool _showSecret = false;

  @override
  void initState() {
    super.initState();
    _updateCode();
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() {
        _remainingSeconds = TotpService.getRemainingSeconds();
        if (_remainingSeconds == 30 || _remainingSeconds == 0) {
          _updateCode();
        }
      });
    });
  }

  void _updateCode() {
    if (widget.item.totpSecret != null &&
        TotpService.isValidSecret(widget.item.totpSecret!)) {
      setState(() {
        _currentCode = TotpService.generateTOTP(secret: widget.item.totpSecret!);
      });
    }
  }

  Future<void> _setupTotp() async {
    final secretController = TextEditingController();
    
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1A1A20),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '2FA Kurulumu',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Authenticator uygulamanızdaki secret key\'i yapıştırın',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.6),
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: secretController,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Secret Key (Base32)',
                  hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.4)),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.05),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        final newSecret = TotpService.generateSecret();
                        secretController.text = newSecret;
                      },
                      icon: const Icon(Icons.refresh),
                      label: const Text('Yeni Oluştur'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    final secret = secretController.text.trim();
                    if (TotpService.isValidSecret(secret)) {
                      final updated = widget.item.copyWith(totpSecret: secret);
                      widget.onUpdate(updated);
                      Navigator.pop(context);
                      _updateCode();
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Geçersiz secret key'),
                          backgroundColor: Colors.redAccent,
                        ),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF7C4DFF),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: const Text('Kaydet'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _removeTotp() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A20),
        title: const Text('2FA Kaldır', style: TextStyle(color: Colors.white)),
        content: const Text(
          'İki faktörlü kimlik doğrulamayı kaldırmak istediğinize emin misiniz?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Kaldır', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final updated = widget.item.copyWith(totpSecret: null);
      widget.onUpdate(updated);
      setState(() => _currentCode = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasTotp = widget.item.totpSecret != null &&
        TotpService.isValidSecret(widget.item.totpSecret!);

    return Scaffold(
      backgroundColor: const Color(0xFF0E0E11),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0E0E11),
        elevation: 0,
        title: const Text('2FA Kod', style: TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          if (hasTotp)
            IconButton(
              onPressed: _removeTotp,
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              tooltip: '2FA Kaldır',
            ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // Hesap bilgisi
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFF7C4DFF).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.key, color: Color(0xFF7C4DFF)),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.item.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.item.username,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.6),
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 40),
            
            if (hasTotp) ...[
              // TOTP Kodu
              Container(
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF7C4DFF).withValues(alpha: 0.3),
                      const Color(0xFF7C4DFF).withValues(alpha: 0.1),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: const Color(0xFF7C4DFF).withValues(alpha: 0.5),
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      _currentCode ?? '------',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 48,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 8,
                        fontFamily: 'monospace',
                      ),
                    ),
                    const SizedBox(height: 20),
                    // Süre göstergesi
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 60,
                          height: 60,
                          child: CircularProgressIndicator(
                            value: _remainingSeconds / 30,
                            strokeWidth: 6,
                            backgroundColor: Colors.white.withValues(alpha: 0.1),
                            valueColor: AlwaysStoppedAnimation(
                              _remainingSeconds < 10
                                  ? Colors.redAccent
                                  : const Color(0xFF7C4DFF),
                            ),
                          ),
                        ),
                        Text(
                          '$_remainingSeconds',
                          style: TextStyle(
                            color: _remainingSeconds < 10
                                ? Colors.redAccent
                                : Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Kod $_remainingSeconds saniye içinde yenilenecek',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.6),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              // Kopyala butonu
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _currentCode != null
                      ? () {
                          Clipboard.setData(ClipboardData(text: _currentCode!));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Kod kopyalandı')),
                          );
                        }
                      : null,
                  icon: const Icon(Icons.copy),
                  label: const Text('Kodu Kopyala'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF7C4DFF),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // Secret göster/gizle
              TextButton.icon(
                onPressed: () => setState(() => _showSecret = !_showSecret),
                icon: Icon(_showSecret ? Icons.visibility_off : Icons.visibility),
                label: Text(_showSecret ? 'Secret Key Gizle' : 'Secret Key Göster'),
              ),
              if (_showSecret)
                Container(
                  margin: const EdgeInsets.only(top: 16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
                  ),
                  child: Column(
                    children: [
                      SelectableText(
                        widget.item.totpSecret!,
                        style: const TextStyle(
                          color: Colors.amber,
                          fontFamily: 'monospace',
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Bu secret key\'i kimseyle paylaşmayın!',
                        style: TextStyle(
                          color: Colors.amber.withValues(alpha: 0.8),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
            ] else ...[
              // Kurulum gerekli
              Icon(
                Icons.security_outlined,
                size: 80,
                color: Colors.white.withValues(alpha: 0.3),
              ),
              const SizedBox(height: 24),
              Text(
                '2FA Kurulumu Yok',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Bu hesap için iki faktörlü kimlik doğrulama kurulumu yapılmamış.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.6),
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _setupTotp,
                  icon: const Icon(Icons.add),
                  label: const Text('2FA Ekle'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF7C4DFF),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

