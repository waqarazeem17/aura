import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/favorites_provider.dart';

/// Heart toggle for a song. Fills with the accent when liked.
class FavoriteButton extends StatelessWidget {
  const FavoriteButton({super.key, required this.songId, this.size = 24});

  final int songId;
  final double size;

  @override
  Widget build(BuildContext context) {
    final liked =
        context.select<FavoritesProvider, bool>((f) => f.isFavorite(songId));
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      iconSize: size,
      tooltip: liked ? 'Remove from Liked' : 'Add to Liked',
      icon: AnimatedScale(
        scale: liked ? 1.0 : 0.92,
        duration: const Duration(milliseconds: 150),
        child: Icon(
          liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          color: liked ? scheme.primary : scheme.onSurfaceVariant,
        ),
      ),
      onPressed: () => context.read<FavoritesProvider>().toggle(songId),
    );
  }
}
