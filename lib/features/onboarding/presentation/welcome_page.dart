import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/di/injection.dart';
import '../../../core/prefs/app_prefs.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/illustration.dart';

class _Slide {
  const _Slide(this.illustration, this.title, this.body);

  final Illustration illustration;
  final String title;
  final String body;
}

const _slides = [
  _Slide(
    Illustration.intro360,
    'Every car, inspected in 360°',
    'An inspector photographs each car all the way round and inside, and '
        'marks every scratch and dent. Turn it with your finger before you '
        'offer.',
  ),
  _Slide(
    Illustration.introOffer,
    'Offer with a small deposit',
    'A refundable deposit shows sellers you mean it. You get it back if you '
        "don't win, and it counts toward the price if you do.",
  ),
  _Slide(
    Illustration.introGroup,
    'Bid on 2–3 cars, buy one',
    'Put cars in a group in the order you want them. Win more than one and '
        'you get your favourite.',
  ),
];

/// Three illustrated screens shown the first time BidCar opens, and again
/// from "How BidCar works" in the account menu ([replay]).
class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key, this.replay = false});

  final bool replay;

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (widget.replay) {
      context.pop();
      return;
    }
    if (sl.isRegistered<AppPrefs>()) await sl<AppPrefs>().markIntroSeen();
    // The router's redirect now sees the intro as done and moves on to
    // login (or home, if already signed in).
    if (mounted) context.go(AppRoutes.login);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final last = _page == _slides.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: TextButton(
                  key: const Key('intro-skip'),
                  onPressed: _finish,
                  child: Text(widget.replay ? 'Close' : 'Skip'),
                ),
              ),
            ),
            Expanded(
              child: PageView(
                key: const Key('intro-pages'),
                controller: _pages,
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  for (final slide in _slides)
                    SingleChildScrollView(
                      padding: AppSpacing.screen,
                      child: Column(
                        children: [
                          AppSpacing.gapLg,
                          IllustrationImage(slide.illustration, height: 220),
                          AppSpacing.gapXl,
                          Text(
                            slide.title,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          AppSpacing.gapMd,
                          Text(
                            slide.body,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            // Page dots: which of the three you're on.
            Semantics(
              label: 'Page ${_page + 1} of ${_slides.length}',
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _slides.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: i == _page ? 24 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _page
                            ? theme.colorScheme.primary
                            : theme.colorScheme.outlineVariant,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: FilledButton.icon(
                key: const Key('intro-next'),
                onPressed: last
                    ? _finish
                    : () => _pages.nextPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOutCubic,
                      ),
                icon: Icon(
                  last ? Icons.check_rounded : Icons.arrow_forward_rounded,
                ),
                label: Text(
                  last ? (widget.replay ? 'Done' : 'Get started') : 'Next',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
