import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/widgets/one_time_tip.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/empty_view.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../auth/domain/entities/user_role.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../offers/presentation/cubit/offers_cubits.dart';
import '../../../offers/presentation/widgets/offer_history.dart';
import '../../../offers/presentation/widgets/offer_sheet.dart';
import '../../domain/bidding_window.dart';
import '../../domain/entities/damage_hotspot.dart';
import '../../domain/entities/listing.dart';
import '../cubit/listing_detail_cubit.dart';
import '../spin/damage_sheet.dart';
import '../spin/severity_colors.dart';
import '../spin/spin_image.dart';
import '../widgets/favourite_button.dart';
import '../seller/seller_window_actions.dart';
import '../widgets/spin_stage.dart';
import '../widgets/window_countdown.dart';
import 'photo_gallery_page.dart';

/// One car: a 360° tab (exterior and interior spins, price, facts and the
/// inspection report) and a Photos tab (labelled exterior and interior
/// shots). Follows the listing live, so a new top offer appears at once.
class ListingDetailPage extends StatelessWidget {
  const ListingDetailPage({
    super.key,
    required this.listingId,
    this.cubit,
    this.preloadSpin = true,
  });

  final String listingId;

  /// Lets tests supply the Cubit and skip photo preloading.
  final ListingDetailCubit? cubit;
  final bool preloadSpin;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => (cubit ?? sl<ListingDetailCubit>())..watch(listingId),
      child: BlocBuilder<ListingDetailCubit, ListingDetailState>(
        builder: (context, state) => switch (state) {
          ListingDetailLoading() => Scaffold(
            appBar: AppBar(),
            body: const LoadingView(),
          ),
          ListingDetailNotFound() => Scaffold(
            appBar: AppBar(),
            body: const EmptyView(
              icon: Icons.car_crash_outlined,
              title: 'This car is no longer listed',
              message: 'It may have been sold or withdrawn.',
            ),
          ),
          ListingDetailFailure(:final message) => Scaffold(
            appBar: AppBar(),
            body: ErrorView(
              message: message,
              onRetry: () =>
                  context.read<ListingDetailCubit>().watch(listingId),
            ),
          ),
          ListingDetailLoaded(:final listing) => _DetailView(
            listing: listing,
            preloadSpin: preloadSpin,
          ),
        },
      ),
    );
  }
}

class _DetailView extends StatelessWidget {
  const _DetailView({required this.listing, required this.preloadSpin});

  final Listing listing;
  final bool preloadSpin;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthCubit>().state;
    final me = auth is Authenticated ? auth.user : null;
    return BlocProvider(
      // Not lazy: start listening now, not when the offer list is first
      // scrolled into view.
      lazy: false,
      create: (_) => sl<OffersCubit>()..watch(listing.id),
      child: BlocListener<ListingDetailCubit, ListingDetailState>(
        // Only when this buyer held the top offer and now someone else does.
        listenWhen: (previous, current) =>
            me != null &&
            previous is ListingDetailLoaded &&
            current is ListingDetailLoaded &&
            previous.listing.topBidderId == me.uid &&
            current.listing.topBidderId != me.uid &&
            current.listing.isLive,
        listener: (context, state) {
          final top = (state as ListingDetailLoaded).listing.highestBid;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              key: const Key('outbid-notice'),
              content: Text(
                "You've been outbid. The top offer is now "
                '${Formatters.pkr(top ?? 0)}.',
              ),
            ),
          );
        },
        child: DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: AppBar(
              title: Text(listing.title),
              actions: [FavouriteButton(listingId: listing.id)],
              bottom: const TabBar(
                tabs: [
                  Tab(key: Key('tab-360'), text: '360°'),
                  Tab(key: Key('tab-photos'), text: 'Photos'),
                ],
              ),
            ),
            // Swiping between tabs is off: a sideways drag must turn the
            // car, not switch tabs. Tap the tab bar to switch instead.
            body: TabBarView(
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _OverviewTab(
                  listing: listing,
                  preloadSpin: preloadSpin,
                  me: me,
                ),
                _PhotosTab(listing: listing),
              ],
            ),
            bottomNavigationBar: _OfferBar(listing: listing, me: me),
          ),
        ),
      ),
    );
  }
}

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({
    required this.listing,
    required this.preloadSpin,
    required this.me,
  });

  final Listing listing;
  final bool preloadSpin;
  final AppUser? me;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = listing;
    return ListView(
      key: const Key('overview-tab'),
      padding: AppSpacing.screen,
      children: [
        if (me != null && me!.uid == l.sellerId) ...[
          SellerWindowStatus(
            listing: l,
            seller: me!,
            onSeeOffers: () => context.push(AppRoutes.listingOffers(l.id)),
            showOffersButton: false,
          ),
          AppSpacing.gapLg,
        ],
        const OneTimeTip(
          id: 'spin',
          icon: Icons.touch_app_outlined,
          text:
              'Drag sideways to turn the car, pinch to zoom, and tap a '
              'coloured dot to see damage up close.',
          padding: EdgeInsets.only(bottom: AppSpacing.md),
        ),
        SpinStage(listing: l, preload: preloadSpin),
        AppSpacing.gapXl,
        Text(l.title, style: theme.textTheme.headlineSmall),
        AppSpacing.gapXs,
        Row(
          children: [
            Text(
              'Asking ',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            Expanded(
              child: AskingPrice(
                askingPrice: l.askingPrice,
                previousAskingPrice: l.previousAskingPrice,
                short: false,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
        AppSpacing.gapLg,
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            _Fact(icon: Icons.calendar_today_rounded, text: '${l.year}'),
            _Fact(icon: Icons.speed_rounded, text: Formatters.km(l.mileageKm)),
            _Fact(icon: Icons.place_outlined, text: l.city),
            _Fact(icon: Icons.settings_rounded, text: l.transmission),
            _Fact(icon: Icons.local_gas_station_outlined, text: l.fuel),
          ],
        ),
        AppSpacing.gapXl,
        _InspectionReport(listing: l),
        AppSpacing.gapXl,
        OfferHistory(listing: l, myId: me?.uid),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
          AppSpacing.gapSm,
          Text(text, style: theme.textTheme.labelLarge),
        ],
      ),
    );
  }
}

class _InspectionReport extends StatelessWidget {
  const _InspectionReport({required this.listing});

  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final findings = listing.hotspots;

    return Column(
      key: const Key('inspection-report'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.verified_rounded, color: theme.colorScheme.primary),
            AppSpacing.gapSm,
            Text('Inspection report', style: theme.textTheme.titleMedium),
          ],
        ),
        AppSpacing.gapXs,
        Text(
          'Checked and photographed by a BidCar inspector. Tap a finding to '
          'see it close up.',
          style: theme.textTheme.bodySmall,
        ),
        AppSpacing.gapMd,
        if (findings.isEmpty)
          Card(
            child: ListTile(
              leading: Icon(Icons.check_circle_rounded, color: palette.success),
              title: const Text('No damage found'),
              subtitle: const Text('Body, glass and cabin all in good order.'),
            ),
          )
        else
          for (final h in findings)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Card(
                child: ListTile(
                  key: Key('finding-${h.id}'),
                  leading: CircleAvatar(
                    radius: 7,
                    backgroundColor: severityColor(context, h.severity),
                  ),
                  title: Text(h.title),
                  subtitle: Text(
                    '${h.severity.label} · '
                    '${h.view == SpinView.interior ? 'Interior' : 'Exterior'}',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showDamageSheet(
                    context,
                    h,
                    closeUp: h.closeUpUrl == null
                        ? null
                        : spinImage(h.closeUpUrl!),
                  ),
                ),
              ),
            ),
      ],
    );
  }
}

class _PhotosTab extends StatelessWidget {
  const _PhotosTab({required this.listing});

  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final exterior = [
      ...listing.keyExteriorPhotos,
      ...listing.damageCloseUps(PhotoSection.exterior),
    ];
    final interior = [
      ...listing.interiorPhotos,
      ...listing.damageCloseUps(PhotoSection.interior),
    ];
    // One list for the gallery, so swiping runs from exterior into interior.
    final all = [...exterior, ...interior];

    return CustomScrollView(
      key: const Key('photos-tab'),
      slivers: [
        for (final (title, photos, offset) in [
          ('Exterior', exterior, 0),
          ('Interior', interior, exterior.length),
        ])
          if (photos.isNotEmpty) ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.xl,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              sliver: SliverToBoxAdapter(
                child: Text(
                  '$title · ${photos.length}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: AppSpacing.md,
                  crossAxisSpacing: AppSpacing.md,
                  childAspectRatio: 1.15,
                ),
                itemCount: photos.length,
                itemBuilder: (context, i) => _PhotoTile(
                  photo: photos[i],
                  onTap: () => openPhotoGallery(context, all, offset + i),
                ),
              ),
            ),
          ],
        const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xl)),
      ],
    );
  }
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({required this.photo, required this.onTap});

  final ListingPhoto photo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      key: Key('photo-${photo.label}'),
      onTap: onTap,
      borderRadius: AppRadius.card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: Hero(
                tag: photoHeroTag(photo),
                child: Image(
                  image: spinImage(photo.url),
                  fit: BoxFit.cover,
                  width: double.infinity,
                  errorBuilder: (_, _, _) => ColoredBox(
                    color: theme.colorScheme.surfaceContainerHighest,
                  ),
                ),
              ),
            ),
          ),
          AppSpacing.gapXs,
          Text(
            photo.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium,
          ),
        ],
      ),
    );
  }
}

/// Price and the live top offer, pinned to the bottom. Offers arrive with
/// the offers feature; the button is disabled until then.
class _OfferBar extends StatelessWidget {
  const _OfferBar({required this.listing, required this.me});

  final Listing listing;
  final AppUser? me;

  Future<void> _makeOffer(BuildContext context) async {
    final buyer = me;
    if (buyer == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final offer = await showOfferSheet(context, buyer: buyer);
    if (offer == null) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Your offer of ${Formatters.pkr(offer.amount)} is the top offer.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final bid = listing.highestBid;
    final mine = me != null && me!.uid == listing.sellerId;
    final leading = me != null && listing.topBidderId == me!.uid;
    // Inspectors and managers can look, but the rules refuse their offers.
    final staff = me != null && me!.role != UserRole.user;
    final phase = BiddingWindow.phaseOf(listing, appClock.now());
    final open = phase == ListingPhase.open;
    final sold = phase == ListingPhase.sold;

    final heldForMe =
        phase == ListingPhase.reserved && listing.reservedFor == me?.uid;
    final caption = switch (phase) {
      ListingPhase.sold => 'Sold',
      ListingPhase.reserved when heldForMe => 'Held for you',
      ListingPhase.reserved => 'Offer accepted',
      ListingPhase.withdrawn => 'No longer listed',
      ListingPhase.open when bid == null => 'Asking price',
      ListingPhase.open when leading => 'Your offer leads',
      ListingPhase.open => 'Top offer',
      _ => 'Bidding closed',
    };
    final countText =
        '${listing.offerCount} '
        '${listing.offerCount == 1 ? 'offer' : 'offers'}'
        '${open ? ' so far' : ''}';

    // The seller's button follows the phase (see offers, choose one,
    // renew, re-inspect); a buyer can only make an offer while bidding is
    // open.
    final Widget button;
    if (mine) {
      final (label, Key key, VoidCallback onPressed) = switch (phase) {
        ListingPhase.awaitingRenewal => (
          'Renew bidding',
          const Key('bar-renew'),
          () => _sellerAction(
            context,
            () => showRenewSheet(context, listing: listing, seller: me!),
          ),
        ),
        ListingPhase.needsReinspection => (
          'Re-inspect',
          const Key('bar-reinspect'),
          () => _sellerAction(
            context,
            () => confirmReinspection(context, listing: listing, seller: me!),
          ),
        ),
        ListingPhase.deciding => (
          'Choose an offer',
          const Key('see-offers'),
          () => context.push(AppRoutes.listingOffers(listing.id)),
        ),
        _ => (
          listing.offerCount == 0
              ? 'Offers'
              : 'See offers (${listing.offerCount})',
          const Key('see-offers'),
          () => context.push(AppRoutes.listingOffers(listing.id)),
        ),
      };
      button = FilledButton.tonal(
        key: key,
        onPressed: phase == ListingPhase.withdrawn ? null : onPressed,
        child: Text(label),
      );
    } else if (heldForMe) {
      // The seller accepted this buyer's offer; they choose in My offers.
      button = FilledButton(
        key: const Key('decide-now'),
        onPressed: () => context.go(AppRoutes.myOffers),
        child: const Text('Decide now'),
      );
    } else {
      button = FilledButton(
        key: const Key('make-offer'),
        onPressed: open && me != null && !staff
            ? () => _makeOffer(context)
            : null,
        child: Text(switch (phase) {
          ListingPhase.open when staff => 'Members only',
          ListingPhase.sold => 'Sold',
          ListingPhase.open when leading => 'Raise offer',
          ListingPhase.open => 'Make an offer',
          ListingPhase.deciding => 'Seller deciding',
          _ => 'Bidding closed',
        }),
      );
    }

    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLowest,
          border: Border(
            top: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    caption,
                    key: const Key('detail-price-caption'),
                    style: theme.textTheme.labelSmall,
                  ),
                  Text(
                    Formatters.pkrShort(bid ?? listing.askingPrice),
                    key: const Key('detail-price'),
                    style: AppTypography.price.copyWith(
                      color: bid == null || sold
                          ? theme.colorScheme.onSurface
                          : palette.bid,
                    ),
                  ),
                  if (bid != null)
                    Text(countText, style: theme.textTheme.bodySmall),
                  if (open) WindowCountdown(endsAt: listing.windowEndsAt),
                ],
              ),
            ),
            SizedBox(width: 160, child: button),
          ],
        ),
      ),
    );
  }

  Future<void> _sellerAction(
    BuildContext context,
    Future<String?> Function() action,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final message = await action();
    if (message != null) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }
}
