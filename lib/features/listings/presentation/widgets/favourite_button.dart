import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/favourites_cubit.dart';

/// Heart that saves or un-saves a listing. Rebuilds only when this
/// listing's saved state changes (BlocSelector), not on every favourite.
class FavouriteButton extends StatelessWidget {
  const FavouriteButton({
    super.key,
    required this.listingId,
    this.onImage = false,
  });

  final String listingId;

  /// On a photo: white heart on a dark circle, readable on any picture.
  final bool onImage;

  @override
  Widget build(BuildContext context) {
    return BlocSelector<FavouritesCubit, Set<String>, bool>(
      selector: (ids) => ids.contains(listingId),
      builder: (context, saved) {
        final scheme = Theme.of(context).colorScheme;
        final icon = Icon(
          saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          color: saved
              ? scheme.error
              : (onImage ? Colors.white : scheme.onSurfaceVariant),
        );
        return IconButton(
          key: Key('favourite-$listingId'),
          tooltip: saved ? 'Remove from saved' : 'Save',
          style: onImage
              ? IconButton.styleFrom(
                  backgroundColor: Colors.black.withValues(alpha: 0.35),
                )
              : null,
          icon: icon,
          onPressed: () => context.read<FavouritesCubit>().toggle(listingId),
        );
      },
    );
  }
}
