import 'package:hive/hive.dart';

part 'playlist.g.dart';

@HiveType(typeId: 0)
class Playlist extends HiveObject {
  @HiveField(0)
  String id;

  @HiveField(1)
  String name;

  /// Ordered MediaStore song ids.
  @HiveField(2)
  List<int> songIds;

  /// songId -> repeat count. Absent means 1 (normal playback).
  @HiveField(3)
  Map<int, int> repeatCounts;

  Playlist({
    required this.id,
    required this.name,
    List<int>? songIds,
    Map<int, int>? repeatCounts,
  })  : songIds = songIds ?? [],
        repeatCounts = repeatCounts ?? {};

  int repeatOf(int songId) => repeatCounts[songId] ?? 1;
}
