import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../settings/state/settings_provider.dart';
import '../data/ytdlp.dart';
import '../state/download_store.dart';
import '../widgets/downloader_widgets.dart';
import 'downloads_library_screen.dart';

// yt-dlp's ytsearchN has no offset - "more results" means re-querying with a
// bigger N. Each step grows the ask so a long scroll doesn't turn into one
// request per few rows.
const _pageSize = 20;

const _suggestions = [
  'lofi hip hop',
  'Imagine Dragons',
  'nature documentary 4k',
  'top hits 2026',
];

class DownloadSearchScreen extends StatefulWidget {
  const DownloadSearchScreen({super.key, this.autofocus = false});
  final bool autofocus;

  @override
  State<DownloadSearchScreen> createState() => _DownloadSearchScreenState();
}

class _DownloadSearchScreenState extends State<DownloadSearchScreen> {
  // Results are held as a plain growing list rather than a Future handed to a
  // FutureBuilder. Swapping in a new Future rebuilt the whole ListView, which is
  // what used to throw the scroll position back to the top after loading more.
  final _items = <SearchResult>[];
  final _controller = TextEditingController();
  String _query = '';
  int _limit = _pageSize;
  int _searchSeq = 0;
  bool _loading = false;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_loadingMore || _loading || !_hasMore || _query.isEmpty) return;
    if (_scroll.position.pixels < _scroll.position.maxScrollExtent - 600) return;
    _loadMore();
  }

  void _submit(String raw) {
    final input = raw.trim();
    if (input.isEmpty) return;
    if (looksLikeUrl(input)) {
      _openDetails(input, 'Link');
      return;
    }
    FocusScope.of(context).unfocus();
    _runSearch(input);
  }

  Future<void> _paste() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text?.trim() ?? '';
      if (text.isEmpty) return;
      _controller.text = text;
      _controller.selection =
          TextSelection.collapsed(offset: _controller.text.length);
      _submit(text);
    } catch (_) {
      // Clipboard may be unavailable on some OEM builds; ignore.
    }
  }

  Future<void> _runSearch(String query) async {
    final seq = ++_searchSeq;
    setState(() {
      _query = query;
      _limit = _pageSize;
      _hasMore = true;
      _loading = true;
      _loadingMore = false;
      _error = null;
      _items.clear();
    });
    try {
      final results = await search(query, limit: _pageSize);
      // A newer search may have started while this one was in flight.
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _items
          ..clear()
          ..addAll(results);
        _hasMore = results.length >= _pageSize;
        _loading = false;
      });
    } on YtDlpException catch (e) {
      if (mounted && seq == _searchSeq) {
        setState(() => (_error = e.message, _loading = false));
      }
    } catch (_) {
      if (mounted && seq == _searchSeq) {
        setState(() =>
            (_error = 'Could not search right now. Try again.', _loading = false));
      }
    }
  }

  Future<void> _loadMore() async {
    final seq = _searchSeq;
    final query = _query;
    setState(() => _loadingMore = true);
    final next = _limit + _pageSize;
    try {
      final results = await search(query, limit: next);
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _limit = next;
        _hasMore = results.length >= next; // fewer than asked means we hit the end
        // Append only what's new, so existing rows keep their identity and the
        // list does not jump.
        if (results.length > _items.length) {
          _items.addAll(results.sublist(_items.length));
        }
        _loadingMore = false;
      });
    } catch (_) {
      if (mounted && seq == _searchSeq) {
        setState(() => (_loadingMore = false, _hasMore = false));
      }
    }
  }

  void _openDetails(String url, String title) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => DetailsScreen(url: url, title: title)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _controller,
          autofocus: widget.autofocus,
          textInputAction: TextInputAction.search,
          onSubmitted: _submit,
          decoration: InputDecoration(
            hintText: 'Search or paste a link',
            border: InputBorder.none,
            suffixIcon: IconButton(
              icon: Icon(Icons.content_paste_rounded,
                  size: 20, color: scheme.onSurfaceVariant),
              tooltip: 'Paste link',
              onPressed: _paste,
            ),
          ),
        ),
      ),
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    if (_loading) return const _Skeleton();
    if (_error != null) {
      return _Message(
        icon: Icons.cloud_off_rounded,
        title: 'Search failed',
        text: _error!,
        actionLabel: 'Try again',
        onAction: () => _runSearch(_query),
      );
    }
    if (_query.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
        children: [
          Icon(Icons.manage_search_rounded,
              size: 56, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 14),
          const Text('Find something to keep',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(
            'Type a song or video name, or paste a link from your clipboard. Everything is fetched on this device.',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 13.5,
                height: 1.35,
                color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 26),
          Text('TRY A SEARCH',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 1.4,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.primary,
              )),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in _suggestions)
                ActionChip(
                  label: Text(s),
                  onPressed: () {
                    _controller.text = s;
                    _runSearch(s);
                  },
                ),
            ],
          ),
        ],
      );
    }
    if (_items.isEmpty) {
      return _Message(
        icon: Icons.search_off_rounded,
        title: 'No matches',
        text: 'Nothing matched "$_query". Try different words.',
      );
    }
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.symmetric(vertical: 8),
      // Keeps rows alive while scrolling so thumbnails don't reload.
      cacheExtent: 800,
      itemCount: _items.length + (_hasMore ? 1 : 0),
      itemBuilder: (context, i) {
        if (i >= _items.length) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }
        final r = _items[i];
        return _ResultTile(
          result: r,
          onTap: () => _openDetails(r.url, r.title),
        );
      },
    );
  }
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({required this.result, required this.onTap});
  final SearchResult result;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final meta = [result.uploader, formatDuration(result.duration)]
        .where((s) => s.isNotEmpty)
        .join(' · ');
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DownloadThumb(
              id: result.id,
              url: result.thumbnail,
              audio: false,
              width: 116,
              height: 65,
              radius: 12,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    result.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 14.5, fontWeight: FontWeight.w600, height: 1.25),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12.5, color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Icon(Icons.download_for_offline_outlined,
                  size: 20, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class DetailsScreen extends StatefulWidget {
  const DetailsScreen({super.key, required this.url, required this.title});
  final String url, title;

  @override
  State<DetailsScreen> createState() => _DetailsScreenState();
}

class _DetailsScreenState extends State<DetailsScreen> {
  late Future<MediaInfo> _future = mediaInfo(widget.url);
  bool _showAudio = false;
  bool _autoTabApplied = false;
  bool _starting = false;

  void _retry() {
    _autoTabApplied = false;
    setState(() => _future = mediaInfo(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Download',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
      ),
      body: FutureBuilder<MediaInfo>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const _DetailsLoading();
          }
          if (snap.hasError) {
            final err = snap.error;
            return _Message(
              icon: Icons.error_outline_rounded,
              title: 'Could not load this link',
              text: err is YtDlpException
                  ? err.message
                  : humanizeYtDlpError('$err'),
              actionLabel: 'Retry',
              onAction: _retry,
            );
          }
          final info = snap.data!;
          // Audio-only links (SoundCloud, podcasts, ...) have nothing to show in
          // the Video tab, so open on Audio and let quick download fetch audio.
          if (!_autoTabApplied) {
            _autoTabApplied = true;
            _showAudio = info.video.isEmpty && info.audio.isNotEmpty;
          }
          final settings = context.watch<SettingsProvider>();
          final pick = settings.pickDefaultVideo(info.video);
          final quickAudio =
              pick == null && info.audio.isNotEmpty ? info.audio.first : null;
          final quick = pick ?? quickAudio;
          final quickIsAudio = pick == null && quickAudio != null;
          final asMp3 = settings.downloadAudioQuality == 'mp3';
          final meta = [
            if ((info.uploader ?? '').isNotEmpty) info.uploader!,
            if (info.duration != null) formatDuration(info.duration),
          ].join(' · ');

          return ListView(
            padding: const EdgeInsets.only(bottom: 28),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: _InfoHeader(info: info, meta: meta),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: _starting || quick == null
                            ? null
                            : () => _start(
                                  context,
                                  info,
                                  quick,
                                  quickIsAudio,
                                  _qualityLabel(quick.label, quickIsAudio, asMp3),
                                ),
                        icon: const Icon(Icons.bolt_rounded),
                        label: Text(
                          quick == null
                              ? 'No formats reported'
                              : 'Quick download · ${quickIsAudio ? 'Audio' : pick!.label.split(' · ').first}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: false,
                      icon: const Icon(Icons.movie_outlined, size: 18),
                      label: Text('Video (${info.video.length})'),
                    ),
                    ButtonSegment(
                      value: true,
                      icon: const Icon(Icons.music_note_rounded, size: 18),
                      label: Text('Audio (${info.audio.length})'),
                    ),
                  ],
                  selected: {_showAudio},
                  onSelectionChanged: (s) =>
                      setState(() => _showAudio = s.first),
                ),
              ),
              if (_showAudio) ...[
                const SectionLabel('Audio format'),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: false,
                        icon: Icon(Icons.high_quality_outlined, size: 18),
                        label: Text('Original'),
                      ),
                      ButtonSegment(
                        value: true,
                        icon: Icon(Icons.audio_file_outlined, size: 18),
                        label: Text('Convert to MP3'),
                      ),
                    ],
                    selected: {asMp3},
                    onSelectionChanged: (s) => context
                        .read<SettingsProvider>()
                        .setDownloadAudioQuality(s.first ? 'mp3' : 'original'),
                  ),
                ),
              ],
              if (!_showAudio)
                ..._formatRows(
                  context,
                  info,
                  info.video,
                  audio: false,
                  asMp3: false,
                )
              else
                ..._formatRows(
                  context,
                  info,
                  info.audio,
                  audio: true,
                  asMp3: asMp3,
                ),
              if ((_showAudio ? info.audio : info.video).isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    _showAudio
                        ? 'No separate audio-only streams for this link — try the video formats.'
                        : 'No video formats were reported for this link.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  static String _qualityLabel(String label, bool audio, bool mp3) =>
      audio && mp3 ? '$label → MP3' : label;

  List<Widget> _formatRows(
    BuildContext context,
    MediaInfo info,
    List<MediaFormat> formats, {
    required bool audio,
    required bool asMp3,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return [
      SectionLabel(audio ? 'Choose audio quality' : 'Choose video quality'),
      for (final f in formats)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: AuraCard(
            radius: 14,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            onTap: _starting
                ? null
                : () => _start(
                      context,
                      info,
                      f,
                      audio,
                      _qualityLabel(f.label, audio, asMp3),
                    ),
            child: Row(
              children: [
                AccentBadge(
                  icon: audio
                      ? Icons.music_note_rounded
                      : Icons.high_quality_rounded,
                  size: 36,
                  light: audio,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(f.label,
                          style: const TextStyle(
                              fontSize: 14.5, fontWeight: FontWeight.w600)),
                      if (f.note != null &&
                          f.note!.isNotEmpty &&
                          f.note!.toLowerCase() != 'video only' &&
                          f.note!.toLowerCase() != 'audio only')
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            f.note!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 12, color: scheme.onSurfaceVariant),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  info.mergedSize(f) == null
                      ? ''
                      : formatBytes(info.mergedSize(f)!),
                  style: kMonoText.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(width: 8),
                Icon(Icons.download_rounded, size: 20, color: scheme.primary),
              ],
            ),
          ),
        ),
    ];
  }

  Future<void> _start(
    BuildContext context,
    MediaInfo info,
    MediaFormat f,
    bool audio,
    String qualityLabel,
  ) async {
    setState(() => _starting = true);
    final store = context.read<DownloadStore>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await store.start(DownloadRequest(
        url: info.url.isEmpty ? widget.url : info.url,
        title: info.title,
        formatId: f.id,
        audioFormat: audio ? (_settingsAudio(context) ? 'mp3' : 'best') : null,
        thumbnail: info.thumbnail,
        quality: qualityLabel,
      ));
      if (!mounted) return;
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(
        // Flutter treats action snackbars as persistent by default; this one is
        // a short confirmation, so let it time out on its own.
        persist: false,
        content: Text('Added to downloads · ${audio ? 'Audio' : 'Video'}'),
        action: SnackBarAction(
          label: 'View',
          onPressed: () {
            messenger.hideCurrentSnackBar();
            navigator.push(
              MaterialPageRoute(
                builder: (_) => DownloadsLibraryScreen(initialAudio: audio),
              ),
            );
          },
        ),
      ));
    } on YtDlpException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      messenger.showSnackBar(
          const SnackBar(content: Text('Could not start the download.')));
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  bool _settingsAudio(BuildContext context) =>
      context.read<SettingsProvider>().downloadAudioQuality == 'mp3';
}

class _InfoHeader extends StatelessWidget {
  const _InfoHeader({required this.info, required this.meta});
  final MediaInfo info;
  final String meta;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        scheme.primary.withValues(alpha: 0.30),
                        scheme.surfaceContainerHighest,
                      ],
                    ),
                  ),
                  child: Icon(Icons.movie_creation_outlined,
                      size: 46, color: scheme.primary.withValues(alpha: 0.7)),
                ),
                if (info.thumbnail != null)
                  Image.network(
                    info.thumbnail!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    loadingBuilder: (context, child, progress) =>
                        progress == null ? child : const SizedBox.shrink(),
                  ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 60,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.55),
                        ],
                      ),
                    ),
                  ),
                ),
                if (info.duration != null)
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        formatDuration(info.duration),
                        style: kMonoText.copyWith(
                            color: Colors.white, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          info.title,
          style: const TextStyle(
              fontSize: 18, fontWeight: FontWeight.w800, height: 1.25),
        ),
        if (meta.isNotEmpty) ...[
          const SizedBox(height: 5),
          Text(meta,
              style: TextStyle(
                  fontSize: 13, color: scheme.onSurfaceVariant)),
        ],
      ],
    );
  }
}

class _DetailsLoading extends StatelessWidget {
  const _DetailsLoading();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = scheme.surfaceContainerHighest;
    Widget bar(double w, double h) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            color: base,
            borderRadius: BorderRadius.circular(8),
          ),
        );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: Container(
            decoration: BoxDecoration(
              color: base,
              borderRadius: BorderRadius.circular(18),
            ),
          ),
        ),
        const SizedBox(height: 16),
        bar(double.infinity, 18),
        const SizedBox(height: 10),
        bar(160, 12),
        const SizedBox(height: 20),
        Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 10),
              Text('Fetching formats…',
                  style: TextStyle(
                      fontSize: 13, color: scheme.onSurfaceVariant)),
            ],
          ),
        ),
      ],
    );
  }
}

class _Skeleton extends StatefulWidget {
  const _Skeleton();

  @override
  State<_Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<_Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).colorScheme.surfaceContainerHighest;
    return FadeTransition(
      opacity: Tween(begin: 0.45, end: 0.95).animate(_controller),
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: 8,
        physics: const NeverScrollableScrollPhysics(),
        itemBuilder: (context, i) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 116,
                height: 65,
                decoration: BoxDecoration(
                  color: base,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 4),
                    Container(height: 12, color: base),
                    const SizedBox(height: 8),
                    FractionallySizedBox(
                      widthFactor: 0.6,
                      child: Container(height: 12, color: base),
                    ),
                    const SizedBox(height: 10),
                    FractionallySizedBox(
                      widthFactor: 0.4,
                      child: Container(height: 10, color: base),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.text,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 74,
              height: 74,
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 32, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            Text(title,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 13.5, height: 1.35, color: scheme.onSurfaceVariant),
            ),
            if (onAction != null && actionLabel != null) ...[
              const SizedBox(height: 18),
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}
