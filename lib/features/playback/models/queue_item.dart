import 'package:on_audio_query/on_audio_query.dart';

class QueueItem {
  final SongModel song;
  final int repeatIndex; // 1-based position within this song's repeat block
  final int repeatTotal;

  const QueueItem(this.song, {this.repeatIndex = 1, this.repeatTotal = 1});

  bool get isRepeated => repeatTotal > 1;
}
