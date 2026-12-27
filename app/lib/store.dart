import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'models.dart';

/// Everything kept on the device: channels, saved videos and the server URL.
class AppStore extends ChangeNotifier {
  AppStore._(this._prefs);

  final SharedPreferencesAsync _prefs;
  final List<ChannelInfo> channels = [];
  final List<Video> saved = [];
  late Api api;

  static Future<AppStore> load() async {
    final store = AppStore._(SharedPreferencesAsync());
    store.api = Api(await store._prefs.getString('server') ?? Api.defaultUrl());
    store.channels.addAll(await store._readList('channels', ChannelInfo.fromJson));
    store.saved.addAll(await store._readList('saved', Video.fromJson));
    return store;
  }

  Future<List<T>> _readList<T>(String key, T Function(Map<String, dynamic>) parse) async {
    try {
      final raw = await _prefs.getString(key);
      if (raw == null) return [];
      return [for (final item in jsonDecode(raw) as List) parse(item as Map<String, dynamic>)];
    } catch (e) {
      debugPrint('Could not read $key: $e');
      return [];
    }
  }

  bool isSaved(String id) => saved.any((v) => v.id == id);
  bool hasChannel(String id) => channels.any((c) => c.id == id);

  Future<void> toggleSaved(Video video) async {
    if (isSaved(video.id)) {
      saved.removeWhere((v) => v.id == video.id);
    } else {
      saved.insert(0, video);
    }
    notifyListeners();
    await _prefs.setString('saved', jsonEncode([for (final v in saved) v.toJson()]));
  }

  Future<void> addChannel(ChannelInfo channel) async {
    if (hasChannel(channel.id)) return;
    channels.add(channel);
    await _writeChannels();
  }

  Future<void> removeChannel(String id) async {
    channels.removeWhere((c) => c.id == id);
    await _writeChannels();
  }

  Future<void> _writeChannels() async {
    notifyListeners();
    await _prefs.setString('channels', jsonEncode([for (final c in channels) c.toJson()]));
  }

  Future<void> setServer(String url) async {
    api = Api(url.trim().replaceAll(RegExp(r'/+$'), ''));
    notifyListeners();
    await _prefs.setString('server', api.baseUrl);
  }
}

class StoreScope extends InheritedNotifier<AppStore> {
  const StoreScope({super.key, required AppStore store, required super.child})
      : super(notifier: store);

  static AppStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}
