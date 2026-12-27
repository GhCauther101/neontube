import 'package:flutter/material.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'channel_screen.dart';

class ChannelsScreen extends StatefulWidget {
  const ChannelsScreen({super.key});

  @override
  State<ChannelsScreen> createState() => _ChannelsScreenState();
}

class _ChannelsScreenState extends State<ChannelsScreen> {
  final _text = TextEditingController();
  bool _adding = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final input = _text.text.trim();
    if (input.isEmpty || _adding) return;
    final store = StoreScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _adding = true);
    try {
      final page = await store.api.channel(input);
      await store.addChannel(page.channel!);
      _text.clear();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    }
    if (mounted) setState(() => _adding = false);
  }

  void _open(ChannelInfo channel) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => ChannelScreen(channel.id, channel.name)));

  @override
  Widget build(BuildContext context) {
    final channels = StoreScope.of(context).channels;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: TextField(
          controller: _text,
          onSubmitted: (_) => _add(),
          decoration: InputDecoration(
            hintText: '@handle, channel link or UC… id',
            prefixIcon: const Icon(Icons.satellite_alt),
            suffixIcon: _adding
                ? const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2))
                : IconButton(tooltip: 'Add channel', icon: const Icon(Icons.add), onPressed: _add),
          ),
        ),
      ),
      Expanded(
        child: channels.isEmpty
            ? const EmptyState(Icons.hub_outlined, 'No channels yet. Add one above.')
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: channels.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, i) {
                  final c = channels[i];
                  return GlassCard(
                    child: ListTile(
                      onTap: () => _open(c),
                      leading: CircleAvatar(
                        backgroundImage: c.avatar.isEmpty ? null : NetworkImage(c.avatar),
                        child: c.avatar.isEmpty ? const Icon(Icons.person) : null,
                      ),
                      title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      trailing: IconButton(
                        tooltip: 'Remove channel',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => StoreScope.of(context).removeChannel(c.id),
                      ),
                    ),
                  );
                },
              ),
      ),
    ]);
  }
}
