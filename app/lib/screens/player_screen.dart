import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models.dart';
import '../server_player.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'channel_screen.dart';

/// Video details, server download and playback.
class PlayerScreen extends StatefulWidget {
  const PlayerScreen(this.video, {super.key});
  final Video video;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  final _playerKey = GlobalKey<ServerPlayerState>();
  Future<String>? _description;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _description ??= StoreScope.of(context).api.description(widget.video.id);
  }

  @override
  Widget build(BuildContext context) {
    final video = widget.video;
    final store = StoreScope.of(context);
    final saved = store.isSaved(video.id);
    return NeonBackground(
      child: Scaffold(
        body: SafeArea(
          child: Column(children: [
            const ScreenHeader('VIDEO'),
            Expanded(child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: ListView(padding: const EdgeInsets.all(16), children: [
              ServerPlayer(video, key: _playerKey),
              const SizedBox(height: 16),
              Text(video.title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              Wrap(spacing: 12, runSpacing: 8, children: [
                FilledButton.icon(
                  onPressed: () => store.toggleSaved(video),
                  icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border),
                  label: Text(saved ? 'Saved' : 'Save'),
                ),
                if (video.channelId.isNotEmpty)
                  OutlinedButton.icon(
                    onPressed: () {
                      _playerKey.currentState?.pause();
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => ChannelScreen(video.channelId, video.author)),
                      );
                    },
                    icon: const Icon(Icons.hub_outlined),
                    label: Text(video.author.isEmpty ? 'Channel' : video.author),
                  ),
                // Opens the video in the YouTube app or a browser.
                OutlinedButton.icon(
                  onPressed: () => launchUrl(
                    Uri.https('www.youtube.com', '/watch', {'v': video.id}),
                    mode: LaunchMode.externalApplication,
                  ),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Open in YouTube'),
                ),
              ]),
              const SizedBox(height: 16),
              _DownloadCommand(video.id),
              const SizedBox(height: 16),
              FutureBuilder<String>(
                future: _description,
                builder: (context, snap) => snap.hasData && snap.data!.isNotEmpty
                    ? GlassCard(child: Padding(padding: const EdgeInsets.all(14), child: Text(snap.data!)))
                    : const SizedBox.shrink(),
              ),
            ]),
          ),
            )),
          ]),
        ),
      ),
    );
  }
}

/// Alternative to the server: a yt-dlp command to run on your own computer.
class _DownloadCommand extends StatelessWidget {
  const _DownloadCommand(this.videoId);
  final String videoId;

  String get _command => 'yt-dlp -f "bv*+ba/b" --merge-output-format mp4 '
      '"https://www.youtube.com/watch?v=$videoId"';

  Future<void> _copy(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: _command));
    messenger.showSnackBar(const SnackBar(content: Text('Command copied')));
  }

  @override
  Widget build(BuildContext context) => GlassCard(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Expanded(
                child: Text('YT-DLP COMMAND',
                    style: TextStyle(color: cyan, fontWeight: FontWeight.w800, letterSpacing: 2)),
              ),
              IconButton(tooltip: 'Copy command', icon: const Icon(Icons.copy), onPressed: () => _copy(context)),
            ]),
            SelectableText(_command, style: const TextStyle(fontFamily: 'monospace', color: cyan)),
            const SizedBox(height: 8),
            Text('Run on a computer with yt-dlp, FFmpeg and Deno installed. '
                'Only download videos you own or have permission to copy.',
                style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: .6))),
          ]),
        ),
      );
}
