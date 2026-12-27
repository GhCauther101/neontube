import 'package:flutter/material.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

class ChannelScreen extends StatefulWidget {
  const ChannelScreen(this.channelId, this.name, {super.key});
  final String channelId, name;

  @override
  State<ChannelScreen> createState() => _ChannelScreenState();
}

class _ChannelScreenState extends State<ChannelScreen> {
  ChannelInfo? _info;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final added = store.hasChannel(widget.channelId);
    return NeonBackground(
      child: Scaffold(
        body: SafeArea(
          child: Column(children: [
            ScreenHeader(
              _info?.name ?? widget.name,
              action: IconButton(
                tooltip: added ? 'Remove channel' : 'Save channel',
                icon: Icon(added ? Icons.star : Icons.star_border, color: added ? magenta : null),
                onPressed: added
                    ? () => store.removeChannel(widget.channelId)
                    : _info == null
                        ? null
                        : () => store.addChannel(_info!),
              ),
            ),
            Expanded(
              child: PagedVideos(
                load: (cursor) => store.api.channel(widget.channelId, cursor: cursor),
                onChannel: (info) => setState(() => _info = info),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
