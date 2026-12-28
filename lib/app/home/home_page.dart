import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/widgets/bidcar_logo.dart';
import '../../features/auth/presentation/widgets/account_button.dart';
import '../../features/bidding/presentation/pages/activity_page.dart';
import '../router/app_routes.dart';

/// Home for every member. The screen is split by the golden ratio: the top
/// 61.8% is the search, the main reason people open the app; the bottom
/// 38.2% is the second job, posting your own car for sale.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  /// 1 : 1.618. As flex weights the parts are 618 and 382 of 1000.
  static const searchFlex = 618;
  static const sellFlex = 382;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // The keyboard covers the sell section instead of squashing the
      // layout; the search box sits in the top part and stays visible.
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: const BidCarLogo(size: 22),
        actions: [
          IconButton(
            key: const Key('home-my-offers'),
            tooltip: 'My offers',
            onPressed: () => context.push(AppRoutes.myOffers),
            icon: const Icon(Icons.gavel_rounded),
          ),
          const ActivityBell(),
          const AccountButton(),
        ],
      ),
      body: const SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: searchFlex, child: _SearchHero()),
            Expanded(flex: sellFlex, child: _SellSection()),
          ],
        ),
      ),
    );
  }
}

/// The focal point: headline, search box and quick picks on the brand blue.
class _SearchHero extends StatefulWidget {
  const _SearchHero();

  @override
  State<_SearchHero> createState() => _SearchHeroState();
}

class _SearchHeroState extends State<_SearchHero> {
  final _query = TextEditingController();

  static const _quickPicks = [
    'Toyota Corolla',
    'Honda Civic',
    'Suzuki Alto',
    'Under 30 lakh',
  ];

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _search(String query) {
    final trimmed = query.trim();
    FocusScope.of(context).unfocus();
    context.push(
      Uri(
        path: AppRoutes.listings,
        queryParameters: trimmed.isEmpty ? null : {'q': trimmed},
      ).toString(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final onHero = scheme.onPrimary;

    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        0,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.primary,
            Color.lerp(scheme.primary, Colors.black, 0.35)!,
          ],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Find your next car',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: onHero,
                    ),
                  ),
                  AppSpacing.gapSm,
                  Text(
                    'Every car inspected, shown in 360°, with live offers.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: onHero.withValues(alpha: 0.85),
                    ),
                  ),
                  AppSpacing.gapXl,
                  TextField(
                    key: const Key('home-search'),
                    controller: _query,
                    textInputAction: TextInputAction.search,
                    onSubmitted: _search,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: scheme.onSurface,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Make, model or city',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: IconButton(
                        key: const Key('home-search-go'),
                        tooltip: 'Search',
                        icon: const Icon(Icons.arrow_forward_rounded),
                        onPressed: () => _search(_query.text),
                      ),
                      fillColor: scheme.surfaceContainerLowest,
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(999),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(999),
                        borderSide: BorderSide(
                          color: scheme.secondary,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                  AppSpacing.gapLg,
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final pick in _quickPicks)
                        _QuickPick(label: pick, onTap: () => _search(pick)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A translucent pill on the blue hero. Drawn by hand rather than with a
/// Chip, so the app-wide chip theme (white cards) can't repaint it.
class _QuickPick extends StatelessWidget {
  const _QuickPick({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onHero = theme.colorScheme.onPrimary;
    return Material(
      color: onHero.withValues(alpha: 0.14),
      shape: StadiumBorder(
        side: BorderSide(color: onHero.withValues(alpha: 0.35)),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(color: onHero),
          ),
        ),
      ),
    );
  }
}

/// Second job: post your own car. Leads to "My listings".
class _SellSection extends StatelessWidget {
  const _SellSection();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Selling a car?', style: theme.textTheme.titleMedium),
          AppSpacing.gapSm,
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.secondary.withValues(
                        alpha: 0.14,
                      ),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Icon(
                      Icons.sell_outlined,
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                  AppSpacing.gapMd,
                  Expanded(
                    child: Text(
                      'We inspect it, shoot it in 360° and buyers compete '
                      'with live offers.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AppSpacing.gapMd,
          FilledButton.icon(
            key: const Key('home-post-listing'),
            onPressed: () => context.push(AppRoutes.sell),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Post a listing'),
          ),
          TextButton(
            onPressed: () => context.push(AppRoutes.spinPreview),
            child: const Text('See how a 360° listing looks'),
          ),
        ],
      ),
    );
  }
}
