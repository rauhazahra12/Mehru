import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/mehru_colors.dart';
import '../../core/theme/mehru_typography.dart';
import '../../providers/onboarding_provider.dart';
import '../../widgets/mehru_arch_frame.dart';
import '../../widgets/mehru_button.dart';

class _OnboardingSlideData {
  const _OnboardingSlideData({
    required this.stepLabel,
    required this.title,
    required this.description,
    required this.icon,
    required this.accentTag,
  });

  final String stepLabel;
  final String title;
  final String description;
  final IconData icon;
  final String accentTag;
}

/// Three-step first-launch onboarding introducing:
/// 1. Discovering & renting occasionwear
/// 2. Gul — AI-powered personal stylist
/// 3. Earning money by lending outfits
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.onLoginTap});

  final VoidCallback? onLoginTap;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  static const List<_OnboardingSlideData> _slides = [
    _OnboardingSlideData(
      stepLabel: '0 1  /  0 3',
      title: 'Dress for the\noccasion.',
      description: 'Discover extraordinary Pakistani occasionwear from independent boutiques and verified outfit owners across your city.',
      icon: Icons.checkroom_outlined,
      accentTag: 'CURATED RENTALS',
    ),
    _OnboardingSlideData(
      stepLabel: '0 2  /  0 3',
      title: 'Meet Gul,\nyour AI stylist.',
      description: 'Get personal look planning, dupatta and jewellery pairing, and measurement-based fit guidance tailored to real available outfits.',
      icon: Icons.auto_awesome_outlined,
      accentTag: 'GUL · PERSONAL STYLIST',
    ),
    _OnboardingSlideData(
      stepLabel: '0 3  /  0 3',
      title: 'Make it yours.\nThen pass it on.',
      description: 'List occasionwear from your wardrobe or boutique, manage rental dates with confidence, and earn from every celebration.',
      icon: Icons.diamond_outlined,
      accentTag: 'LEND & EARN',
    ),
  ];

  bool get _isLastPage => _currentPage == _slides.length - 1;

  Future<void> _finishOnboarding() async {
    await context.read<OnboardingProvider>().completeOnboarding();
  }

  Future<void> _nextPage() async {
    if (_isLastPage) {
      await _finishOnboarding();
    } else {
      await _pageController.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MehruColors.ivory,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'M E H R U',
                    style: MehruTypography.eyebrow(color: MehruColors.wine),
                  ),
                  TextButton(
                    onPressed: _finishOnboarding,
                    child: Text(
                      'Skip',
                      style: MehruTypography.bodyMedium(
                        color: MehruColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _slides.length,
                  onPageChanged: (index) {
                    setState(() => _currentPage = index);
                  },
                  itemBuilder: (context, index) {
                    final slide = _slides[index];
                    return LayoutBuilder(
                      builder: (context, constraints) {
                        final archHeight = (constraints.maxHeight * 0.44).clamp(
                          180.0,
                          290.0,
                        );
                        final archWidth = archHeight * 0.78;
                        return SingleChildScrollView(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: constraints.maxHeight,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                MehruArchFrame(
                                  width: archWidth,
                                  height: archHeight,
                                  borderColor: MehruColors.rose,
                                  backgroundColor: MehruColors.blushLight,
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Container(
                                        width: 68,
                                        height: 68,
                                        decoration: BoxDecoration(
                                          color: MehruColors.surface,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: MehruColors.blush,
                                          ),
                                        ),
                                        child: Icon(
                                          slide.icon,
                                          size: 32,
                                          color: MehruColors.wine,
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      Text(
                                        slide.accentTag,
                                        textAlign: TextAlign.center,
                                        style: MehruTypography.eyebrow(
                                          color: MehruColors.wine,
                                        ).copyWith(fontSize: 10),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 28),
                                Text(
                                  slide.stepLabel,
                                  style: MehruTypography.eyebrow(),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  slide.title,
                                  textAlign: TextAlign.center,
                                  style: MehruTypography.displayMedium(),
                                ),
                                const SizedBox(height: 12),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  child: Text(
                                    slide.description,
                                    textAlign: TextAlign.center,
                                    style: MehruTypography.bodyLarge(),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_slides.length, (index) {
                  final active = index == _currentPage;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    height: 6,
                    width: active ? 26 : 8,
                    decoration: BoxDecoration(
                      color: active ? MehruColors.wine : MehruColors.beigeDark,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 24),
              MehruButton(
                label: _isLastPage ? 'Get Started' : 'Next',
                icon: Icons.arrow_forward_rounded,
                onPressed: _nextPage,
              ),
              const SizedBox(height: 8),
              if (_isLastPage && widget.onLoginTap != null)
                TextButton(
                  onPressed: () async {
                    await _finishOnboarding();
                    widget.onLoginTap?.call();
                  },
                  child: Text(
                    'Already a member? Sign in',
                    style: MehruTypography.bodyMedium(color: MehruColors.wine),
                  ),
                )
              else
                const SizedBox(height: 36),
            ],
          ),
        ),
      ),
    );
  }
}
