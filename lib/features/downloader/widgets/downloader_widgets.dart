import 'dart:io';

import 'package:flutter/material.dart';

import '../data/thumbnail_cache.dart';
import '../data/ytdlp.dart';

/// Small accent-free section marker used by the downloader screens, matching the
/// Settings tab's uppercase labels.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          letterSpacing: 1.4,
          fontWeight: FontWeight.w700,
          color: scheme.primary,
        ),
      ),
    );
  }
}

/// Thumbnail for a search result or saved download: local cache first, network
/// fallback, then a tinted placeholder with a media icon.
class DownloadThumb extends StatefulWidget {
  const DownloadThumb({
    super.key,
    required this.id,
    required this.url,
    required this.audio,
    this.width = 104,
    this.height = 60,
    this.radius = 12,
  });

  final String id;
  final String? url;
  final bool audio;
  final double width;
  final double height;
  final double radius;

  @override
  State<DownloadThumb> createState() => _DownloadThumbState();
}

class _DownloadThumbState extends State<DownloadThumb> {
  bool _warmed = false;

  @override
  void initState() {
    super.initState();
    _warm();
  }

  @override
  void didUpdateWidget(covariant DownloadThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url || oldWidget.id != widget.id) {
      _warmed = false;
      _warm();
    }
  }

  void _warm() {
    if (_warmed || widget.url == null || widget.url!.isEmpty) return;
    _warmed = true;
    ThumbnailCache.warm(widget.url, widget.id).then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cached = ThumbnailCache.cachedPath(widget.url, widget.id);
    final fallback = Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.primary.withValues(alpha: widget.audio ? 0.26 : 0.18),
            scheme.primary.withValues(alpha: 0.04),
          ],
        ),
        borderRadius: BorderRadius.circular(widget.radius),
      ),
      child: Icon(
        widget.audio ? Icons.music_note_rounded : Icons.movie_creation_outlined,
        size: widget.height * 0.42,
        color: scheme.primary,
      ),
    );

    Widget child;
    if (cached != null) {
      child = Image.file(
        File(cached),
        width: widget.width,
        height: widget.height,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => fallback,
      );
    } else if (widget.url != null && widget.url!.isNotEmpty) {
      child = Image.network(
        widget.url!,
        width: widget.width,
        height: widget.height,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => fallback,
        loadingBuilder: (context, child, progress) =>
            progress == null ? child : fallback,
      );
    } else {
      child = fallback;
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: SizedBox(width: widget.width, height: widget.height, child: child),
    );
  }
}

/// A rounded card matching Aura's flat surfaces.
class AuraCard extends StatelessWidget {
  const AuraCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.radius = 18,
    this.color,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = color ?? scheme.surfaceContainer;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(radius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// A small gradient icon badge used on quick-access tiles and empty states.
class AccentBadge extends StatelessWidget {
  const AccentBadge({
    super.key,
    required this.icon,
    this.size = 40,
    this.light = false,
  });

  final IconData icon;
  final double size;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = light
        ? Color.lerp(scheme.primary, Colors.white, 0.25)!
        : scheme.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(icon, color: accent, size: size * 0.52),
    );
  }
}

/// Formats a count + size line like "3 files · 42 MB".
String historySummary(int count, int bytes) => count == 0
    ? 'Nothing yet'
    : '$count file${count == 1 ? '' : 's'}${bytes > 0 ? ' · ${formatBytes(bytes)}' : ''}';

/// Small tabular numeric text style.
const kMonoText = TextStyle(
  fontSize: 12,
  fontFeatures: [FontFeature.tabularFigures()],
);

/// Convenience wrapper for the app's wordmark text style.
const kDownloaderWordmark = TextStyle(
  fontSize: 24,
  fontWeight: FontWeight.w800,
  letterSpacing: -0.6,
);
