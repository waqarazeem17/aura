import 'package:aura/features/lyrics/lyrics_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses synced LRC with mm:ss.xx timestamps', () {
    final lyrics = LyricsService.parse('''
[00:12.00]First line
[00:15.30]Second line
[01:05.50]Third line
''');
    expect(lyrics.synced, isTrue);
    expect(lyrics.lines.length, 3);
    expect(lyrics.lines[0].time, const Duration(seconds: 12));
    expect(lyrics.lines[1].time,
        const Duration(seconds: 15, milliseconds: 300));
    expect(lyrics.lines[2].time,
        const Duration(minutes: 1, seconds: 5, milliseconds: 500));
    expect(lyrics.lines[2].text, 'Third line');
  });

  test('sorts out-of-order timestamps', () {
    final lyrics = LyricsService.parse('[00:20.00]B\n[00:10.00]A');
    expect(lyrics.lines.map((l) => l.text), ['A', 'B']);
  });

  test('expands multiple timestamps on one line', () {
    final lyrics = LyricsService.parse('[00:05.00][00:30.00]chorus');
    expect(lyrics.lines.length, 2);
    expect(lyrics.lines[0].time, const Duration(seconds: 5));
    expect(lyrics.lines[1].time, const Duration(seconds: 30));
    expect(lyrics.lines.every((l) => l.text == 'chorus'), isTrue);
  });

  test('ignores metadata tags, keeps only lyric lines', () {
    final lyrics = LyricsService.parse('[ar:Artist]\n[00:01.00]hello');
    expect(lyrics.lines.length, 1);
    expect(lyrics.lines[0].text, 'hello');
  });

  test('falls back to plain lyrics when no timestamps', () {
    final lyrics = LyricsService.parse('just\nsome\nwords');
    expect(lyrics.synced, isFalse);
    expect(lyrics.lines.map((l) => l.text), ['just', 'some', 'words']);
    expect(lyrics.lines.every((l) => l.time == null), isTrue);
  });
}
