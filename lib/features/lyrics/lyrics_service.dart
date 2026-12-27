import 'dart:io';

class LyricLine {
  const LyricLine(this.time, this.text);

  /// Null for plain (unsynced) lyrics.
  final Duration? time;
  final String text;
}

class Lyrics {
  const Lyrics(this.lines, {required this.synced});
  final List<LyricLine> lines;
  final bool synced;

  bool get isEmpty => lines.isEmpty;
}

/// Loads lyrics from a sidecar `.lrc` (or `.txt`) file sitting next to the audio
/// file — the common way to ship synced lyrics with local music.
///
/// ponytail: sidecar files only; embedded ID3/USLT lyrics would need a tag
/// library — add one if songs without .lrc files need to show lyrics.
class LyricsService {
  Future<Lyrics?> forFile(String audioPath) async {
    final dot = audioPath.lastIndexOf('.');
    final base = dot >= 0 ? audioPath.substring(0, dot) : audioPath;
    for (final ext in ['.lrc', '.txt']) {
      final file = File('$base$ext');
      if (await file.exists()) {
        try {
          return parse(await file.readAsString());
        } catch (_) {
          // Fall through to the next candidate on a read/parse failure.
        }
      }
    }
    return null;
  }

  /// Parses LRC text. Lines with `[mm:ss.xx]` tags become synced; anything else
  /// is treated as a plain lyric line.
  static Lyrics parse(String raw) {
    final tag = RegExp(r'\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\]');
    final synced = <LyricLine>[];
    final plain = <LyricLine>[];

    for (final rawLine in raw.split(RegExp(r'\r?\n'))) {
      final matches = tag.allMatches(rawLine).toList();
      final text = rawLine.replaceAll(tag, '').trim();
      if (matches.isEmpty) {
        if (text.isNotEmpty) plain.add(LyricLine(null, text));
        continue;
      }
      // A line may carry several timestamps ([t1][t2]words) — emit one each.
      for (final m in matches) {
        final min = int.parse(m.group(1)!);
        final sec = int.parse(m.group(2)!);
        final fracStr = m.group(3);
        var ms = 0;
        if (fracStr != null) {
          ms = fracStr.length == 3
              ? int.parse(fracStr)
              : int.parse(fracStr.padRight(2, '0')) * 10;
        }
        synced.add(LyricLine(
            Duration(minutes: min, seconds: sec, milliseconds: ms), text));
      }
    }

    if (synced.isNotEmpty) {
      synced.sort((a, b) => a.time!.compareTo(b.time!));
      return Lyrics(synced, synced: true);
    }
    return Lyrics(plain, synced: false);
  }
}
