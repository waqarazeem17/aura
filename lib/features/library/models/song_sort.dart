import 'package:on_audio_query/on_audio_query.dart';

enum SongSort {
  title('Name'),
  artist('Artist'),
  album('Album'),
  dateAdded('Date added'),
  dateModified('Date modified'),
  duration('Duration');

  const SongSort(this.label);
  final String label;

  static SongSort fromIndex(int i) =>
      i >= 0 && i < values.length ? values[i] : title;
}

/// Sorts in place-safe fashion: returns a new list ordered by [sort].
/// Text comparisons are case-insensitive so "abba" and "ABBA" sit together.
List<SongModel> sortSongs(
  List<SongModel> songs, {
  required SongSort sort,
  required bool ascending,
}) {
  int cmp(SongModel a, SongModel b) {
    switch (sort) {
      case SongSort.title:
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      case SongSort.artist:
        return (a.artist ?? '').toLowerCase()
            .compareTo((b.artist ?? '').toLowerCase());
      case SongSort.album:
        return (a.album ?? '').toLowerCase()
            .compareTo((b.album ?? '').toLowerCase());
      case SongSort.dateAdded:
        return (a.dateAdded ?? 0).compareTo(b.dateAdded ?? 0);
      case SongSort.dateModified:
        return (a.dateModified ?? 0).compareTo(b.dateModified ?? 0);
      case SongSort.duration:
        return (a.duration ?? 0).compareTo(b.duration ?? 0);
    }
  }

  final out = List<SongModel>.of(songs)..sort(cmp);
  return ascending ? out : out.reversed.toList();
}
