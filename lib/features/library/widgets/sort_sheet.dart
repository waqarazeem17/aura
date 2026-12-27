import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/song_sort.dart';
import '../state/library_provider.dart';

/// Bottom sheet for choosing the song sort field and direction.
Future<void> showSortSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      final library = ctx.watch<LibraryProvider>();
      final scheme = Theme.of(ctx).colorScheme;
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('Sort songs by',
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700)),
            ),
            for (final option in SongSort.values)
              ListTile(
                dense: true,
                title: Text(option.label),
                leading: Icon(
                  library.sort == option
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: library.sort == option
                      ? scheme.primary
                      : scheme.onSurfaceVariant,
                ),
                onTap: () => ctx.read<LibraryProvider>().setSort(option,
                    ascending: library.sortAscending),
              ),
            const Divider(height: 12),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                      value: true,
                      icon: Icon(Icons.arrow_upward_rounded, size: 18),
                      label: Text('Ascending')),
                  ButtonSegment(
                      value: false,
                      icon: Icon(Icons.arrow_downward_rounded, size: 18),
                      label: Text('Descending')),
                ],
                selected: {library.sortAscending},
                showSelectedIcon: false,
                onSelectionChanged: (s) => ctx
                    .read<LibraryProvider>()
                    .setSort(library.sort, ascending: s.first),
              ),
            ),
          ],
        ),
      );
    },
  );
}
