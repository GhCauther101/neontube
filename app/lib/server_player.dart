import 'dart:async';

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api.dart';
import 'models.dart' as models; // media_kit_video also has a `Video`
import 'store.dart';
import 'theme.dart';

/// Asks the server to download a video, then streams it with media_kit.
class ServerPlayer extends StatefulWidget {
  const ServerPlayer(this.video, {super.key});
  final models.Video video;

  @override
  State<ServerPlayer> createState() => ServerPlayerState();
}

class ServerPlayerState extends State<ServerPlayer> with AutomaticKeepAliveClientMixin {
  models.DownloadStatus? _status;
  String? _error;
  Timer? _timer;
  Player? _player;
  VideoController? _controller;
  Api? _api;

  // Keeps playing when scrolled out of view inside the list.
  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_api == null) {
      _api = StoreScope.of(context).api;
      _run(() => _api!.downloadStatus(widget.video.id));
    }
  }

  /// Called before another screen covers this one.
  void pause() => _player?.pause();

  @override
  void dispose() {
    _timer?.cancel();
    _player?.dispose();
    super.dispose();
  }

  /// Runs a request, then keeps polling while the server is busy.
  Future<void> _run(Future<models.DownloadStatus> Function() request) async {
    _timer?.cancel();
    try {
      final status = await request();
      if (!mounted) return;
      setState(() {
        _status = status;
        _error = null;
      });
      if (status.busy) {
        _timer = Timer(const Duration(seconds: 1), () => _run(() => _api!.downloadStatus(widget.video.id)));
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  void _play() {
    final player = Player();
    setState(() {
      _player = player;
      _controller = VideoController(player);
    });
    player.open(Media(_api!.fileUrl(widget.video.id)));
  }

  Future<void> _delete() async {
    final player = _player;
    setState(() {
      _player = null;
      _controller = null;
    });
    await player?.dispose();
    await _run(() => _api!.deleteDownload(widget.video.id));
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final controller = _controller;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      GlassCard(
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: controller != null
              ? Video(controller: controller)
              : Image.network(
                  widget.video.thumbnail,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined, size: 48),
                ),
        ),
      ),
      const SizedBox(height: 12),
      _controls(),
    ]);
  }

  Widget _controls() {
    final status = _status;
    final error = _error ?? status?.error;
    if (_error == null && status == null) return const LinearProgressIndicator();
    if (status != null && status.busy && _error == null) {
      final percent = (status.progress * 100).round();
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        LinearProgressIndicator(value: status.state == 'queued' ? null : status.progress, color: magenta),
        const SizedBox(height: 6),
        Text(status.state == 'queued' ? 'Waiting for the server…' : 'Server is downloading… $percent%'),
      ]);
    }
    final ready = status?.state == 'ready';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (error != null) ...[
        Text(error, style: const TextStyle(color: magenta)),
        const SizedBox(height: 8),
      ],
      Wrap(spacing: 12, runSpacing: 8, children: [
        if (!ready)
          FilledButton.icon(
            onPressed: () => _run(() => _api!.startDownload(widget.video.id)),
            icon: const Icon(Icons.download),
            label: const Text('Download to server'),
          ),
        if (ready && _player == null)
          FilledButton.icon(onPressed: _play, icon: const Icon(Icons.play_arrow), label: const Text('Play')),
        if (ready) ...[
          OutlinedButton.icon(
            onPressed: () => launchUrl(
              Uri.parse(_api!.fileUrl(widget.video.id, download: true)),
              mode: LaunchMode.externalApplication,
            ),
            icon: const Icon(Icons.save_alt),
            label: Text('Save file (${(status!.size / 1048576).toStringAsFixed(1)} MB)'),
          ),
          OutlinedButton.icon(
            onPressed: _delete,
            icon: const Icon(Icons.delete_outline),
            label: const Text('Delete from server'),
          ),
        ],
      ]),
    ]);
  }
}
