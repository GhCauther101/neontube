import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';

import 'screens/channels_screen.dart';
import 'screens/search_screen.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets.dart';
import 'window_chrome.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  await initWindow();
  final store = await AppStore.load();
  runApp(NeonTubeApp(store));
}

class NeonTubeApp extends StatelessWidget {
  const NeonTubeApp(this.store, {super.key});
  final AppStore store;

  @override
  Widget build(BuildContext context) => StoreScope(
        store: store,
        child: MaterialApp(
          title: 'NeonTube',
          debugShowCheckedModeBanner: false,
          theme: neonTheme(),
          builder: (context, child) => WindowFrame(child: child!),
          home: const HomeShell(),
        ),
      );
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  Future<void> _editServer() async {
    final store = StoreScope.of(context);
    var url = store.api.baseUrl;
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Server URL'),
        content: TextFormField(
          initialValue: url,
          autofocus: true,
          keyboardType: TextInputType.url,
          onChanged: (v) => url = v,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, url), child: const Text('Save')),
        ],
      ),
    );
    if (result != null && result.trim().isNotEmpty) await store.setServer(result);
  }

  @override
  Widget build(BuildContext context) {
    final saved = StoreScope.of(context).saved;
    return NeonBackground(
      child: Scaffold(
        // IndexedStack keeps search results when switching tabs.
        body: SafeArea(
          child: IndexedStack(index: _tab, children: [
          const SearchScreen(),
          const ChannelsScreen(),
          saved.isEmpty
              ? const EmptyState(Icons.bookmarks_outlined, 'Saved videos appear here')
              : VideoGrid(saved),
          ]),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          // The last item opens the server dialog instead of switching tabs.
          onDestinationSelected: (i) => i == 3 ? _editServer() : setState(() => _tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.radar), label: 'Search'),
            NavigationDestination(icon: Icon(Icons.hub_outlined), label: 'Channels'),
            NavigationDestination(icon: Icon(Icons.bookmarks_outlined), label: 'Saved'),
            NavigationDestination(icon: Icon(Icons.tune), label: 'Server'),
          ],
        ),
      ),
    );
  }
}
