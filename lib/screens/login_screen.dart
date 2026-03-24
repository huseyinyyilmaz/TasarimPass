import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import '../services/master_key_service.dart';

class LoginScreen extends StatefulWidget {
  final VoidCallback onAuthenticated;
  final bool isFirstSetup;

  const LoginScreen({
    super.key,
    required this.onAuthenticated,
    this.isFirstSetup = false,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class BiometricLockService {
  static final LocalAuthentication _auth = LocalAuthentication();

  static Future<bool> isAvailable() async {
    try {
      final canCheck = await _auth.canCheckBiometrics;
      final hasBiometrics = await _auth.getAvailableBiometrics();
      return canCheck && hasBiometrics.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> authenticate({
    required String reason,
    bool biometricOnly = true,
    bool bypassIfUnavailable = false,
  }) async {
    try {
      final available = await isAvailable();
      if (!available) return bypassIfUnavailable;

      return await _auth.authenticate(
        localizedReason: reason,
        options: AuthenticationOptions(
          biometricOnly: biometricOnly,
          stickyAuth: true,
          sensitiveTransaction: true,
        ),
      );
    } catch (_) {
      return false;
    }
  }
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _hintController = TextEditingController();
  
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _isLoading = false;
  bool _showBiometric = false;
  String? _errorMessage;
  
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );
    _animationController.forward();
    _checkBiometricAvailability();
  }

  Future<void> _checkBiometricAvailability() async {
    final available = await BiometricLockService.isAvailable();
    if (mounted) {
      setState(() => _showBiometric = available && !widget.isFirstSetup);
    }
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    _hintController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _setupMasterKey() async {
    final password = _passwordController.text;
    final confirm = _confirmController.text;

    if (password.length < 8) {
      setState(() => _errorMessage = 'Şifre en az 8 karakter olmalıdır');
      return;
    }

    if (password != confirm) {
      setState(() => _errorMessage = 'Şifreler eşleşmiyor');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final success = await MasterKeyService.setup(password);
      if (success) {
        if (mounted) {
          widget.onAuthenticated();
        }
      } else {
        setState(() => _errorMessage = 'Kurulum başarısız');
      }
    } catch (e) {
      setState(() => _errorMessage = 'Hata: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _unlock() async {
    final password = _passwordController.text;

    if (password.isEmpty) {
      setState(() => _errorMessage = 'Şifre gerekli');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final success = await MasterKeyService.unlock(password);
      if (success) {
        if (mounted) {
          widget.onAuthenticated();
        }
      } else {
        setState(() => _errorMessage = 'Yanlış şifre');
        HapticFeedback.vibrate();
      }
    } catch (e) {
      setState(() => _errorMessage = 'Hata: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _unlockWithBiometric() async {
    setState(() => _isLoading = true);
    
    try {
      // Önce cache'den session'ı restore etmeyi dene
      final restored = await MasterKeyService.restoreSessionFromCache();
      if (restored) {
        final authenticated = await BiometricLockService.authenticate(
          reason: 'Kasaya erişmek için biyometrik doğrulama',
          bypassIfUnavailable: false,
        );
        
        if (authenticated && mounted) {
          widget.onAuthenticated();
          return;
        }
      }
      
      setState(() => _errorMessage = 'Biyometrik doğrulama başarısız');
    } catch (e) {
      setState(() => _errorMessage = 'Hata: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  int _passwordStrength(String password) {
    if (password.isEmpty) return 0;
    int score = 0;
    if (password.length >= 8) score++;
    if (password.length >= 12) score++;
    if (RegExp(r'[A-Z]').hasMatch(password) && RegExp(r'[a-z]').hasMatch(password)) score++;
    if (RegExp(r'[0-9]').hasMatch(password)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(password)) score++;
    return score.clamp(0, 5);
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
      case 4:
        return Colors.lightGreen;
      default:
        return Colors.greenAccent;
    }
  }

  String _strengthText(int score) {
    switch (score) {
      case 0:
      case 1:
        return 'Çok Zayıf';
      case 2:
        return 'Zayıf';
      case 3:
        return 'Orta';
      case 4:
        return 'Güçlü';
      default:
        return 'Çok Güçlü';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E0E11),
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Logo
                  Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF7C4DFF), Color(0xFF651FFF)],
                      ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF7C4DFF).withValues(alpha: 0.3),
                          blurRadius: 20,
                          spreadRadius: 5,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.lock_outline,
                      size: 50,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 32),
                  
                  // Başlık
                  Text(
                    widget.isFirstSetup ? 'Hoş Geldiniz' : 'TasarımPass',
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.isFirstSetup
                        ? 'Güvenliğiniz için bir ana şifre belirleyin'
                        : 'Kasanızı açmak için şifrenizi girin',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(height: 48),
                  
                  // Şifre alanı
                  _buildPasswordField(
                    controller: _passwordController,
                    obscure: _obscurePassword,
                    onToggle: () => setState(() => _obscurePassword = !_obscurePassword),
                    hint: 'Ana Şifre',
                    onSubmitted: widget.isFirstSetup ? null : (_) => _unlock(),
                  ),
                  
                  // Şifre gücü göstergesi (sadece kurulumda)
                  if (widget.isFirstSetup) ...[
                    const SizedBox(height: 8),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _passwordController,
                      builder: (context, value, _) {
                        final strength = _passwordStrength(value.text);
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: strength / 5,
                                backgroundColor: Colors.white10,
                                valueColor: AlwaysStoppedAnimation(_strengthColor(strength)),
                                minHeight: 6,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _strengthText(strength),
                              style: TextStyle(
                                color: _strengthColor(strength),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    
                    // Şifre tekrar alanı
                    _buildPasswordField(
                      controller: _confirmController,
                      obscure: _obscureConfirm,
                      onToggle: () => setState(() => _obscureConfirm = !_obscureConfirm),
                      hint: 'Şifreyi Tekrar Girin',
                      onSubmitted: (_) => _setupMasterKey(),
                    ),
                  ],
                  
                  const SizedBox(height: 24),
                  
                  // Hata mesajı
                  if (_errorMessage != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline, color: Colors.redAccent, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: const TextStyle(color: Colors.redAccent, fontSize: 14),
                            ),
                          ),
                        ],
                      ),
                    ),
                  
                  if (_errorMessage != null) const SizedBox(height: 24),
                  
                  // Buton
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: _isLoading
                          ? null
                          : (widget.isFirstSetup ? _setupMasterKey : _unlock),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF7C4DFF),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation(Colors.white),
                              ),
                            )
                          : Text(
                              widget.isFirstSetup ? 'Kurulumu Tamamla' : 'Kasayı Aç',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                  ),
                  
                  const SizedBox(height: 16),
                  
                  // Biyometrik buton
                  if (_showBiometric)
                    TextButton.icon(
                      onPressed: _isLoading ? null : _unlockWithBiometric,
                      icon: const Icon(Icons.fingerprint, color: Color(0xFF7C4DFF)),
                      label: const Text(
                        'Biyometrik ile Aç',
                        style: TextStyle(color: Color(0xFF7C4DFF)),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPasswordField({
    required TextEditingController controller,
    required bool obscure,
    required VoidCallback onToggle,
    required String hint,
    void Function(String)? onSubmitted,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      style: const TextStyle(color: Colors.white, fontSize: 16),
      onSubmitted: onSubmitted,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.4)),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.05),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF7C4DFF), width: 2),
        ),
        suffixIcon: IconButton(
          icon: Icon(
            obscure ? Icons.visibility_off : Icons.visibility,
            color: Colors.white.withValues(alpha: 0.5),
          ),
          onPressed: onToggle,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      ),
    );
  }
}

