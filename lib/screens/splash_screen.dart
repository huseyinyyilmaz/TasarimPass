import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/auth_service.dart';
import 'setup_wizard_screen.dart';

/// Uygulama başlatma ekranı
/// - Kurulum kontrolü
/// - Kimlik doğrulama
/// - Ana sayfaya yönlendirme
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;
  
  bool _isChecking = true;
  String _statusMessage = 'Yükleniyor...';

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    
    _fadeAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
    
    _scaleAnimation = Tween<double>(begin: 0.8, end: 1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );
    
    _controller.forward();
    _initializeApp();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _initializeApp() async {
    // Minimum splash süresi
    await Future.delayed(const Duration(seconds: 1));
    
    if (!mounted) return;
    
    // 1. Kurulum kontrolü - DETAYLI KONTROL
    final isFirstLaunch = await AuthService.isFirstLaunch();
    final isSetupCompleted = await AuthService.isSetupCompleted();
    final hasServer = await AuthService.hasServerUrl();
    
    debugPrint('SPLASH: isFirstLaunch=$isFirstLaunch, isSetupCompleted=$isSetupCompleted, hasServer=$hasServer');
    
    if (!mounted) return;
    
    // Kurulum tamamlanmamışsa setup wizard'a git
    // Eğer ilk kurulum veya setup tamamlanmamışsa veya sunucu ayarı yoksa
    bool needsSetup = false;
    
    if (!isSetupCompleted) {
      debugPrint('SPLASH: Setup tamamlanmamış, setup gerekli');
      needsSetup = true;
    } else if (!hasServer) {
      debugPrint('SPLASH: Sunucu ayarı yok, setup gerekli');
      needsSetup = true;
    }
    
    if (needsSetup) {
      setState(() => _statusMessage = 'Kurulum başlatılıyor...');
      await Future.delayed(const Duration(milliseconds: 500));
      
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => const SetupWizardScreen(),
          ),
        );
      }
      return;
    }
    
    // 2. Kimlik doğrulama kontrolü
    setState(() => _statusMessage = 'Güvenlik kontrolü...');
    await Future.delayed(const Duration(milliseconds: 500));
    
    final requiresAuth = await AuthService.requiresAuth();
    
    if (!mounted) return;
    
    if (requiresAuth) {
      // Auth gerekli - PIN/Biyometrik doğrulama
      final authenticated = await _performAuthentication();
      
      if (!mounted) return;
      
      if (!authenticated) {
        // Doğrulama başarısız - uygulamadan çık
        setState(() => _statusMessage = 'Erişim reddedildi');
        await Future.delayed(const Duration(seconds: 1));
        SystemNavigator.pop();
        return;
      }
    }
    
    // 3. Ana sayfaya git
    if (mounted) {
      Navigator.pushReplacementNamed(context, '/home');
    }
  }
  
  Future<bool> _performAuthentication() async {
    final canUseBio = await AuthService.canCheckBiometrics();
    final hasEnrolled = await AuthService.hasBiometricsEnrolled();
    
    // Biyometrik varsa dene
    if (canUseBio && hasEnrolled) {
      setState(() => _statusMessage = 'Biyometrik doğrulama...');
      
      final bioResult = await AuthService.authenticateWithBiometrics(
        localizedReason: 'Kasaya erişmek için kimliğinizi doğrulayın',
        stickyAuth: true,
      );
      
      return bioResult;
    }
    
    // Biyometrik yoksa direkt geç (güvenlik kullanıcı sorumluluğunda)
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E0E11),
      body: Center(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            return FadeTransition(
              opacity: _fadeAnimation,
              child: ScaleTransition(
                scale: _scaleAnimation,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Logo
                    Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF7C4DFF), Color(0xFF448AFF)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(30),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF7C4DFF).withValues(alpha: 0.4),
                            blurRadius: 30,
                            spreadRadius: 5,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.security,
                        size: 60,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 32),
                    
                    // App name
                    const Text(
                      'TasarimPass',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Kişisel Şifre Kasası',
                      style: TextStyle(
                        color: Colors.white54,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 48),
                    
                    // Loading indicator
                    if (_isChecking) ...[
                      const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation(Color(0xFF7C4DFF)),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _statusMessage,
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

