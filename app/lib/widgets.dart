import 'package:flutter/material.dart';

import 'models.dart';
import 'screens/player_screen.dart';
import 'store.dart';
import 'theme.dart';

class VideoCard extends StatelessWidget {
  const VideoCard(this.video, {super.key});
  final Video video;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final saved = store.isSaved(video.id);
    final meta = [video.author, video.views, video.published].where((s) => s.isNotEmpty).join('  •  ');
    return GlassCard(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerScreen(video))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: Stack(fit: StackFit.expand, children: [
            Image.network(
              video.thumbnail,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined, size: 40),
            ),
            if (video.duration.isNotEmpty)
              Positioned(
                right: 8,
                bottom: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: night.withValues(alpha: .85),
                    border: Border.all(color: cyan),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(video.duration, style: const TextStyle(fontSize: 12, color: cyan)),
                ),
              ),
          ]),
        ),
        SizedBox(
          height: 82,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(video.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  const Spacer(),
                  Text(meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: .6))),
                ]),
              ),
              IconButton(
                tooltip: saved ? 'Remove from saved' : 'Save video',
                icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border,
                    color: saved ? magenta : Colors.white70),
                onPressed: () => store.toggleSaved(video),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Responsive grid: one column on phones, more on wide screens.
class VideoGrid extends StatelessWidget {
  const VideoGrid(this.videos, {super.key, this.controller, this.footer});
  final List<Video> videos;
  final ScrollController? controller;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final columns = (box.maxWidth / 360).ceil().clamp(1, 5);
        final width = (box.maxWidth - 16 * (columns + 1)) / columns;
        return CustomScrollView(controller: controller, slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                mainAxisExtent: width * 9 / 16 + 84,
              ),
              itemCount: videos.length,
              itemBuilder: (_, i) => VideoCard(videos[i]),
            ),
          ),
          if (footer != null) SliverToBoxAdapter(child: footer),
        ]);
      });
}

/// Loads pages from the server and fetches the next one near the bottom.
class PagedVideos extends StatefulWidget {
  const PagedVideos({super.key, required this.load, this.onChannel});
  final Future<VideoPage> Function(String? cursor) load;
  final ValueChanged<ChannelInfo>? onChannel;

  @override
  State<PagedVideos> createState() => _PagedVideosState();
}

class _PagedVideosState extends State<PagedVideos> {
  final _scroll = ScrollController();
  final List<Video> _videos = [];
  String? _next;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 600 && _next != null && _error == null) _fetch();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetch());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    if (_loading || !mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await widget.load(_next);
      if (!mounted) return;
      final known = {for (final v in _videos) v.id};
      _videos.addAll(page.videos.where((v) => !known.contains(v.id)));
      _next = page.next;
      if (page.channel != null) widget.onChannel?.call(page.channel!);
    } catch (e) {
      _error = '$e';
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    Widget? footer;
    if (_loading) {
      footer = const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
    } else if (_error != null) {
      footer = Padding(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          Text(_error!, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: _fetch, child: const Text('Retry')),
        ]),
      );
    } else if (_next != null) {
      footer = Padding(
        padding: const EdgeInsets.all(16),
        child: Center(child: OutlinedButton(onPressed: _fetch, child: const Text('Load more'))),
      );
    } else if (_videos.isEmpty) {
      footer = const Padding(padding: EdgeInsets.all(32), child: Center(child: Text('No videos found.')));
    }
    return VideoGrid(_videos, controller: _scroll, footer: footer);
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.icon, this.message, {super.key});
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 72, color: cyan, shadows: const [Shadow(color: cyan, blurRadius: 24)]),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center),
          ]),
        ),
      );
}

/// In-page replacement for the app bar on pushed screens.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader(this.title, {super.key, this.action});
  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
        child: Row(children: [
          const BackButton(color: cyan),
          Expanded(
            child: Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(color: cyan)),
          ),
          ?action,
        ]),
      );
}
