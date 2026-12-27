import 'package:flutter/material.dart';

import '../store.dart';
import '../widgets.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _text = TextEditingController();
  String _query = '';
  int _run = 0;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final query = _text.text.trim();
    if (query.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _query = query;
      _run++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final query = _query;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: TextField(
          controller: _text,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            hintText: 'Scan the network…',
            prefixIcon: const Icon(Icons.radar),
            suffixIcon: IconButton(tooltip: 'Search', icon: const Icon(Icons.arrow_forward), onPressed: _submit),
          ),
        ),
      ),
      Expanded(
        child: query.isEmpty
            ? const EmptyState(Icons.travel_explore, 'Type something to search videos')
            : PagedVideos(
                key: ValueKey('$_run ${store.api.baseUrl}'),
                load: (cursor) => store.api.search(query, cursor: cursor),
              ),
      ),
    ]);
  }
}
