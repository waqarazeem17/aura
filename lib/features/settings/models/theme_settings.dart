import 'package:hive/hive.dart';

part 'theme_settings.g.dart';

@HiveType(typeId: 1)
class ThemeSettings extends HiveObject {
  @HiveField(0)
  bool isDark;

  @HiveField(1)
  int accentIndex;

  ThemeSettings({this.isDark = true, this.accentIndex = 0});
}
