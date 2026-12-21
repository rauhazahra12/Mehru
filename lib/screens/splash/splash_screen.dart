import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/mehru_colors.dart';
import '../../core/theme/mehru_typography.dart';
import '../../widgets/mehru_arch_frame.dart';

/// Branded Mehru splash screen matching the Wine & Blush identity in the PDF.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MehruColors.wine,
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Spacer(flex: 3),
                  MehruArchFrame(
                    width: 124,
                    height: 152,
                    borderColor: MehruColors.blush.withValues(alpha: 0.55),
                    backgroundColor: MehruColors.wineDark.withValues(alpha: 0.55),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          AppConstants.appUrduName,
                          style: MehruTypography.urduBrand(
                            fontSize: 30,
                            color: MehruColors.blush,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    AppConstants.appName,
                    style: MehruTypography.displayLarge(
                      color: MehruColors.ivory,
                    ).copyWith(fontSize: 42),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    AppConstants.appTagline,
                    textAlign: TextAlign.center,
                    style: MehruTypography.bodyLarge(
                      color: MehruColors.blush.withValues(alpha: 0.9),
                    ),
                  ),
                  const Spacer(flex: 3),
                  Text(
                    AppConstants.atelierSubtitle,
                    style: MehruTypography.eyebrow(
                      color: MehruColors.blush.withValues(alpha: 0.65),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.8,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        MehruColors.blush.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
