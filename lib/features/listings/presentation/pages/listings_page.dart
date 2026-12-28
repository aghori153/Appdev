import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/empty_view.dart';
import '../../../../core/widgets/illustration.dart';
import '../../../../core/widgets/one_time_tip.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../domain/listing_filter.dart';
import '../bloc/listings_bloc.dart';
import '../cubit/favourites_cubit.dart';
import '../widgets/filter_sheet.dart';
import '../widgets/listing_card.dart';

/// Search results. Creates its own ListingsBloc, so each search screen has
/// its own text, filters and results.
class ListingsPage extends StatelessWidget {
  const ListingsPage({super.key, this.query, this.bloc});

  /// What the member typed or picked on the home screen.
  final String? query;

  /// Lets tests supply the Bloc. The app gets a new one from get_it.
  final ListingsBloc? bloc;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => (bloc ?? sl<ListingsBloc>())
        ..add(ListingsStarted(query: query ?? ''))
        ..add(ListingsFavouritesUpdated(context.read<FavouritesCubit>().state)),
      child: _ListingsView(initialQuery: query ?? ''),
    );
  }
}

class _ListingsView extends StatefulWidget {
  const _ListingsView({required this.initialQuery});

  final String initialQuery;

  @override
  State<_ListingsView> createState() => _ListingsViewState();
}

class _ListingsViewState extends State<_ListingsView> {
  late final _search = TextEditingController(text: widget.initialQuery);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _openFilters(ListingsState state) async {
    final bloc = context.read<ListingsBloc>();
    final next = await showFilterSheet(
      context,
      current: state.filter,
      listings: state.all,
      favouriteIds: state.favouriteIds,
    );
    if (next != null) bloc.add(ListingsFilterChanged(next));
  }

  void _clearAll(ListingsState state) {
    _search.clear();
    context.read<ListingsBloc>().add(
      ListingsFilterChanged(ListingFilter(sort: state.filter.sort)),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Keeps the "Saved" filter in step with hearts tapped anywhere.
    return BlocListener<FavouritesCubit, Set<String>>(
      listener: (context, ids) =>
          context.read<ListingsBloc>().add(ListingsFavouritesUpdated(ids)),
      child: BlocBuilder<ListingsBloc, ListingsState>(
        builder: (context, state) {
          return Scaffold(
            appBar: AppBar(
              titleSpacing: 0,
              title: TextField(
                key: const Key('listings-search'),
                controller: _search,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  hintText: 'Make, model, city or "under 30 lakh"',
                  prefixIcon: Icon(Icons.search_rounded),
                  isDense: true,
                ),
                onChanged: (q) =>
                    context.read<ListingsBloc>().add(ListingsQueryChanged(q)),
              ),
              actions: [
                IconButton(
                  key: const Key('listings-filter'),
                  tooltip: 'Filters',
                  onPressed: state.status == ListingsStatus.loaded
                      ? () => _openFilters(state)
                      : null,
                  icon: Badge(
                    isLabelVisible: state.filter.activeCount > 0,
                    label: Text('${state.filter.activeCount}'),
                    child: const Icon(Icons.tune_rounded),
                  ),
                ),
              ],
            ),
            body: switch (state.status) {
              ListingsStatus.loading => const ListingListSkeleton(),
              ListingsStatus.failure => ErrorView(
                message: state.errorMessage ?? 'Could not load cars.',
                onRetry: () =>
                    context.read<ListingsBloc>().add(const ListingsRetried()),
              ),
              ListingsStatus.loaded when state.isEmptyMarket => EmptyView(
                illustration: Illustration.emptyListings,
                title: 'No cars listed yet',
                message:
                    'Inspected cars will appear here as soon as they '
                    'are published.',
                actionLabel: 'Preview a 360° car',
                onAction: () => context.push(AppRoutes.spinPreview),
              ),
              ListingsStatus.loaded when state.hasNoMatches => EmptyView(
                illustration: Illustration.emptyOffers,
                title: 'No cars match',
                message: 'Try fewer words, or clear the filters.',
                actionLabel: 'Clear search and filters',
                onAction: () => _clearAll(state),
              ),
              ListingsStatus.loaded => _Results(state: state),
            },
          );
        },
      ),
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({required this.state});

  final ListingsState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = state.visible.length;
    return ListView.separated(
      key: const Key('listings-results'),
      padding: AppSpacing.screen,
      itemCount: count + 1,
      separatorBuilder: (_, _) => AppSpacing.gapLg,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Column(
            children: [
              const OneTimeTip(
                id: 'search',
                icon: Icons.lightbulb_outline_rounded,
                text:
                    'Search like you talk: "civic under 50 lakh" or '
                    '"automatic lahore".',
                padding: EdgeInsets.only(bottom: AppSpacing.md),
              ),
              Row(
                children: [
                  Text(
                    '$count ${count == 1 ? 'car' : 'cars'}',
                    key: const Key('listings-count'),
                    style: theme.textTheme.titleSmall,
                  ),
                  const Spacer(),
                  PopupMenuButton<ListingSort>(
                    key: const Key('listings-sort'),
                    tooltip: 'Sort',
                    initialValue: state.filter.sort,
                    onSelected: (sort) => context.read<ListingsBloc>().add(
                      ListingsSortChanged(sort),
                    ),
                    itemBuilder: (_) => [
                      for (final sort in ListingSort.values)
                        PopupMenuItem(value: sort, child: Text(sort.label)),
                    ],
                    child: Row(
                      children: [
                        const Icon(Icons.sort_rounded, size: 18),
                        AppSpacing.gapXs,
                        Text(
                          state.filter.sort.label,
                          style: theme.textTheme.labelLarge,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          );
        }
        final listing = state.visible[i - 1];
        return ListingCard(
          listing: listing,
          onTap: () => context.push(AppRoutes.listing(listing.id)),
        );
      },
    );
  }
}
