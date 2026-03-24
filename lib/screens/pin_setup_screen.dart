import 'package:flutter/material.dart';
import '../services/auth_service.dart';

/// PIN kurulum ekranı (Setup sonrası)
class PinSetupScreen extends StatefulWidget {
  const PinSetupScreen({super.key});

  @override
  State<PinSetupScreen> createState() => _PinSetupScreenState();
}

class _PinSetupScreenState extends State<PinSetupScreen> {
  String _step = 'create'; // create, confirm
  String _firstPin = '';
  String _currentPin = '';
  String _errorMessage = '';
  bool _useBiometric = false;
  bool _canUseBiometric = false;

  @override
  void initState() {
    super.initState();
    _checkBiometricSupport();
  }

  Future<void> _checkBiometricSupport() async {
    final supported = await AuthService.isDeviceSupported();
    final canCheck = await AuthService.canCheckBiometrics();
    final hasEnrolled = await AuthService.hasBiometricsEnrolled();
    
    setState(() {
      _canUseBiometric = supported && canCheck && hasEnrolled;
    });
  }

  void _onKeyPressed(String key) {
    if (_currentPin.length < 8) {
      setState(() {
        _currentPin += key;
        _errorMessage = '';
      });

      if (_currentPin.length >= 4) {
        _processPin();
      }
    }
  }

  void _onBackspace() {
    if (_currentPin.isNotEmpty) {
      setState(() {
        _currentPin = _currentPin.substring(0, _currentPin.length - 1);
        _errorMessage = '';
      });
    }
  }

  Future<void> _processPin() async {
    if (_currentPin.length < 4) return;

    if (_step == 'create') {
      setState(() {
        _firstPin = _currentPin;
        _currentPin = '';
        _step = 'confirm';
      });
    } else if (_step == 'confirm') {
      if (_currentPin == _firstPin) {
        // PIN'leri kaydet
        await AuthService.setPin(_currentPin);
        await AuthService.setBiometricEnabled(_useBiometric);
        await AuthService.completeSetup();
        
        if (mounted) {
          Navigator.pushReplacementNamed(context, '/home');
        }
      } else {
        setState(() {
          _currentPin = '';
          _errorMessage = 'PIN\'ler eşleşmiyor, tekrar deneyin';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _step == 'create' ? 'PIN Kodu Oluştur' : 'PIN\'i Onayla';
    final subtitle = _step == 'create'
        ? 'Kasaya erişmek için 4-8 haneli PIN belirleyin'
        : 'Güvenliğiniz için PIN\'i tekrar girin';

    return Scaffold(
      backgroundColor: const Color(0xFF0E0E11),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                style: const TextStyle(color: Colors.white54),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 48),

              // PIN göstergesi
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(4, (index) {
                  final filled = index < _currentPin.length;
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: filled ? const Color(0xFF7C4DFF) : const Color(0xFF2C2C38),
                      border: Border.all(
                        color: filled ? const Color(0xFF7C4DFF) : Colors.white24,
                      ),
                    ),
                  );
                }),
              ),

              if (_errorMessage.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  _errorMessage,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 14),
                ),
              ],

              const Spacer(),

              // Biyometrik seçeneği (sadece create adımında)
              if (_step == 'create' && _canUseBiometric) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A1A20),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.fingerprint, color: Color(0xFF7C4DFF)),
                      const SizedBox(width: 16),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Biyometrik Doğrulama',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              'Parmak izi veya yüz tanıma ile hızlı giriş',
                              style: TextStyle(
                                color: Colors.white54,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: _useBiometric,
                        onChanged: (v) => setState(() => _useBiometric = v),
                        activeThumbColor: const Color(0xFF7C4DFF),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ],

              // Sayı tuşları
              _buildKeypad(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildKeypad() {
    return Column(
      children: [
        for (var row in [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
          ['', '0', '⌫'],
        ])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: row.map((key) {
                if (key.isEmpty) {
                  return const SizedBox(width: 72);
                }
                if (key == '⌫') {
                  return _buildKey(
                    icon: Icons.backspace_outlined,
                    onTap: _onBackspace,
                  );
                }
                return _buildKey(
                  label: key,
                  onTap: () => _onKeyPressed(key),
                );
              }).toList(),
            ),
          ),
      ],
    );
  }

  Widget _buildKey({String? label, IconData? icon, required VoidCallback onTap}) {
    return Material(
      color: const Color(0xFF2C2C38),
      borderRadius: BorderRadius.circular(36),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(36),
        child: Container(
          width: 72,
          height: 72,
          alignment: Alignment.center,
          child: label != null
              ? Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w600,
                  ),
                )
              : Icon(icon, color: Colors.white70, size: 24),
        ),
      ),
    );
  }
}