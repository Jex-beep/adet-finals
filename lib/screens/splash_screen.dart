import 'dart:async';
import 'package:flutter/material.dart';
import 'onboarding_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  // Entrance animations
  late Animation<double> _fadeIn;
  late Animation<double> _scaleIn;

  // Exit fade
  bool _startFade = false;

  @override
  void didChangeDependencies() {
    precacheImage(const AssetImage('assets/logo.png'), context);
    super.didChangeDependencies();
  }

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    // Logo fades in
    _fadeIn = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.6, curve: Curves.easeOut),
    );

    // Logo scales from 0.75 → 1.0 with a springy overshoot feel
    _scaleIn = Tween<double>(begin: 0.75, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.8, curve: Curves.elasticOut),
      ),
    );

    // Play entrance, then kick off the rest of the flow
    _controller.forward().then((_) => _startAppFlow());
  }

  Future<void> _startAppFlow() async {
    // Hold on splash for ~2s after entrance finishes
    await Future.delayed(const Duration(milliseconds: 2000));
    if (!mounted) return;

    setState(() => _startFade = true);

    // Wait for fade-out before navigating
    await Future.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, anim, _) => const OnboardingScreen(),
        transitionsBuilder: (context, anim, _, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 800),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: AnimatedOpacity(
        opacity: _startFade ? 0.0 : 1.0,
        duration: const Duration(milliseconds: 800),
        child: Center(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              return FadeTransition(
                opacity: _fadeIn,
                child: ScaleTransition(scale: _scaleIn, child: child),
              );
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 50),
              child: Image.asset(
                'assets/logo.png',
                errorBuilder: (context, error, stack) => const Text(
                  "CAMPASS",
                  style: TextStyle(
                    color: Color(0xFFFF8243),
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
