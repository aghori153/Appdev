import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/listing.dart';
import '../../domain/listing_filter.dart';

/// Opens the filter sheet. Returns the new filter, or null if dismissed.
Future<ListingFilter?> showFilterSheet(
  BuildContext context, {
  required ListingFilter current,
  required List<Listing> listings,
  required Set<String> favouriteIds,
}) {
  return showModalBottomSheet<ListingFilter>(
    context: context,
    isScrollControlled: true,
    builder: (_) => FilterSheet(
      initial: current,
      listings: listings,
      favouriteIds: favouriteIds,
    ),
  );
}

/// Filters edited as a draft: nothing changes on the results until
/// "Show N cars" is tapped. The count updates live as choices change.
class FilterSheet extends StatefulWidget {
  const FilterSheet({
    super.key,
    required this.initial,
    required this.listings,
    required this.favouriteIds,
  });

  final ListingFilter initial;
  final List<Listing> listings;
  final Set<String> favouriteIds;

  @override
  State<FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<FilterSheet> {
  late ListingFilter _draft = widget.initial;

  static const _priceStep = 500000; // 5 lakh
  static const _priceCeiling = 10000000; // 1 crore: "any price" above this

  late final List<String> _makes = ListingSearch.makes(widget.listings);
  late final List<String> _cities = ListingSearch.cities(widget.listings);
  late final int _minYear = widget.listings.isEmpty
      ? 2000
      : widget.listings.map((l) => l.year).reduce((a, b) => a < b ? a : b);
  late final int _maxYear = widget.listings.isEmpty
      ? DateTime.now().year
      : widget.listings.map((l) => l.year).reduce((a, b) => a > b ? a : b);

  int get _matchCount => ListingSearch.apply(
    widget.listings,
    _draft,
    favouriteIds: widget.favouriteIds,
  ).length;

  void _update(ListingFilter next) => setState(() => _draft = next);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final yearRange = RangeValues(
      (_draft.minYear ?? _minYear).toDouble(),
      (_draft.maxYear ?? _maxYear).toDouble(),
    );
    final maxPrice = (_draft.maxPrice ?? _priceCeiling).toDouble();

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.xl,
          right: AppSpacing.xl,
          bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
        ),
        child: SingleChildScrollView(
          child: Column(
            key: const Key('filter-sheet'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Filters', style: theme.textTheme.titleLarge),
              AppSpacing.gapLg,
              const _Label('Make'),
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  for (final make in _makes)
                    FilterChip(
                      label: Text(make),
                      selected: _draft.makes.contains(make),
                      onSelected: (on) => _update(
                        _draft.copyWith(
                          makes: on
                              ? {..._draft.makes, make}
                              : ({..._draft.makes}..remove(make)),
                        ),
                      ),
                    ),
                ],
              ),
              AppSpacing.gapLg,
              const _Label('City'),
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  ChoiceChip(
                    label: const Text('Any'),
                    selected: _draft.city == null,
                    onSelected: (_) =>
                        _update(_draft.copyWith(city: () => null)),
                  ),
                  for (final city in _cities)
                    ChoiceChip(
                      label: Text(city),
                      selected: _draft.city == city,
                      onSelected: (_) =>
                          _update(_draft.copyWith(city: () => city)),
                    ),
                ],
              ),
              AppSpacing.gapLg,
              _Label(
                'Year ${yearRange.start.round()} – ${yearRange.end.round()}',
              ),
              if (_maxYear > _minYear)
                RangeSlider(
                  values: yearRange,
                  min: _minYear.toDouble(),
                  max: _maxYear.toDouble(),
                  divisions: _maxYear - _minYear,
                  onChanged: (v) => _update(
                    _draft.copyWith(
                      minYear: () =>
                          v.start.round() == _minYear ? null : v.start.round(),
                      maxYear: () =>
                          v.end.round() == _maxYear ? null : v.end.round(),
                    ),
                  ),
                ),
              _Label(
                maxPrice >= _priceCeiling
                    ? 'Price: any'
                    : 'Price up to ${Formatters.pkrShort(maxPrice.round())}',
              ),
              Slider(
                key: const Key('filter-max-price'),
                value: maxPrice,
                min: _priceStep.toDouble(),
                max: _priceCeiling.toDouble(),
                divisions: _priceCeiling ~/ _priceStep - 1,
                onChanged: (v) => _update(
                  _draft.copyWith(
                    maxPrice: () => v >= _priceCeiling ? null : v.round(),
                  ),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Saved cars only'),
                value: _draft.savedOnly,
                onChanged: (on) => _update(_draft.copyWith(savedOnly: on)),
              ),
              AppSpacing.gapLg,
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _update(_draft.cleared()),
                      child: const Text('Clear'),
                    ),
                  ),
                  AppSpacing.gapMd,
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      key: const Key('filter-apply'),
                      onPressed: () => Navigator.of(context).pop(_draft),
                      child: Text(
                        'Show $_matchCount ${_matchCount == 1 ? 'car' : 'cars'}',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Text(text, style: Theme.of(context).textTheme.titleSmall),
    );
  }
}
