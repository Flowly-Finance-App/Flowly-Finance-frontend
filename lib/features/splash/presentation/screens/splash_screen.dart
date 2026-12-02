import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../auth/presentation/screens/login_screen.dart';
import '../../../main/presentation/screens/main_navigation_screen.dart';
import '../providers/splash_provider.dart';
import '../widgets/splash_logo.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeIn,
    );
    _animationController.forward();
    _navigateNext();
  }

  Future<void> _navigateNext() async {
    final targetFuture = ref
        .read(splashProvider.future)
        .timeout(
          const Duration(seconds: 8),
          onTimeout: () => SplashNavigationTarget.login,
        )
        .catchError((_) => SplashNavigationTarget.login);

    final results = await Future.wait<Object?>([
      Future<void>.delayed(const Duration(milliseconds: 2200)),
      targetFuture,
    ]);

    if (!mounted || _hasNavigated) return;
    _hasNavigated = true;

    final target = results[1] as SplashNavigationTarget;
    final destination = target == SplashNavigationTarget.main
        ? const MainNavigationScreen()
        : const LoginScreen();

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (context) => destination),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      // SafeArea centres the logo in the usable screen, not under the status bar.
      body: SafeArea(
        child: Center(
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: const SplashLogo(),
          ),
        ),
      ),
    );
  }
}