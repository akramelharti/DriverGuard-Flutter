import 'package:flutter/material.dart';
import 'package:ionicons/ionicons.dart';
import 'package:provider/provider.dart';

import '../i18n/i18n.dart';
import '../store/session_store.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/logo.dart';
import '../widgets/pill_button.dart';
import '../widgets/pressable.dart';

class _Slide {
  const _Slide(this.icon, this.title, this.body);
  final IconData? icon;
  final String title;
  final String body;
}

/// Four intro slides: a large illustration, an editorial headline, and a
/// bottom-anchored primary button (Skip in the corner).
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pages = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _finish() => context.read<SessionStore>().setOnboardingComplete(true);

  void _next(int slideCount) {
    if (_index == slideCount - 1) {
      _finish();
      return;
    }
    _pages.nextPage(
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final slides = [
      _Slide(
        null,
        context.t('onboarding.welcome.title'),
        context.t('onboarding.welcome.body'),
      ),
      _Slide(
        Ionicons.eye,
        context.t('onboarding.detect.title'),
        context.t('onboarding.detect.body'),
      ),
      _Slide(
        Ionicons.call,
        context.t('onboarding.rescue.title'),
        context.t('onboarding.rescue.body'),
      ),
      _Slide(
        Ionicons.lockClosed,
        context.t('onboarding.privacy.title'),
        context.t('onboarding.privacy.body'),
      ),
    ];
    final isLast = _index == slides.length - 1;

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 56,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Spacing.page),
                child: Row(
                  children: [
                    Text(
                      '${(_index + 1).toString().padLeft(2, '0')} / '
                      '${slides.length.toString().padLeft(2, '0')}',
                      style: AppText.label.copyWith(
                        color: c.textMuted,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const Spacer(),
                    AnimatedOpacity(
                      duration: const Duration(milliseconds: 200),
                      opacity: isLast ? 0 : 1,
                      child: Pressable(
                        onTap: isLast ? null : _finish,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: c.fill,
                            borderRadius: BorderRadius.circular(Radii.pill),
                          ),
                          child: Text(
                            context.t('onboarding.skip'),
                            style: AppText.label.copyWith(color: c.textSecondary),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pages,
                itemCount: slides.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (context, i) => _SlideView(slide: slides[i]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.page,
                Spacing.sm,
                Spacing.page,
                Spacing.lg,
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < slides.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOutCubic,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _index ? 24 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: i == _index ? c.accent : c.fill,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: Spacing.xl),
                  PillButton(
                    label: isLast
                        ? context.t('onboarding.start')
                        : context.t('onboarding.next'),
                    onPressed: () => _next(slides.length),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlideView extends StatelessWidget {
  const _SlideView({required this.slide});

  final _Slide slide;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LayoutBuilder(
      builder: (context, constraints) {
        final art = (constraints.maxHeight * 0.5).clamp(160.0, 280.0);
        return SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.page + 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0.88, end: 1),
                      duration: const Duration(milliseconds: 600),
                      curve: Curves.easeOutBack,
                      builder: (context, s, child) =>
                          Transform.scale(scale: s, child: child),
                      child: _Illustration(icon: slide.icon, size: art),
                    ),
                  ),
                  const SizedBox(height: Spacing.xxl),
                  Text(
                    slide.title,
                    style: AppText.display.copyWith(
                      color: c.textPrimary,
                      fontSize: 34,
                    ),
                  ),
                  const SizedBox(height: Spacing.md),
                  Text(
                    slide.body,
                    style: AppText.body.copyWith(
                      color: c.textSecondary,
                      fontSize: 16,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Concentric soft discs with either the logo or an icon in the middle.
class _Illustration extends StatelessWidget {
  const _Illustration({required this.icon, required this.size});

  final IconData? icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dark = context.isDark;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c.accent.withValues(alpha: dark ? 0.06 : 0.05),
            ),
          ),
          Container(
            width: size * 0.74,
            height: size * 0.74,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c.accent.withValues(alpha: dark ? 0.10 : 0.08),
            ),
          ),
          if (icon == null)
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(size * 0.12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: dark ? 0.5 : 0.18),
                    blurRadius: 30,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: Logo(size: size * 0.46),
            )
          else
            Container(
              width: size * 0.46,
              height: size * 0.46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color.lerp(c.accent, Colors.white, 0.2)!, c.accent],
                ),
                boxShadow: [
                  BoxShadow(
                    color: c.accent.withValues(alpha: 0.4),
                    blurRadius: 32,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: Icon(icon, size: size * 0.18, color: c.onAccent),
            ),
        ],
      ),
    );
  }
}
