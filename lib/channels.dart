import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

const String _channelsKey = 'quick_answer.channels.v1';
const String _activeChannelKey = 'quick_answer.active_channel';
const String _keyPrefix = 'quick_answer.apikey.';

const ModelChannel kDefaultChannel = ModelChannel(
  id: 'deepseek',
  name: 'DeepSeek',
  baseUrl: 'https://api.deepseek.com',
  model: 'deepseek-flash',
);

class ChannelStore extends ChangeNotifier {
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  final List<ModelChannel> _channels = [];
  String _activeId = kDefaultChannel.id;
  SharedPreferences? _prefs;
  Future<void>? _loadFuture;

  Future<void> load() => ensureLoaded();

  Future<void> ensureLoaded() => _loadFuture ??= _load();

  Future<SharedPreferences> _prefsOrThrow() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  Future<void> _load() async {
    final prefs = await _prefsOrThrow();
    final raw = prefs.getString(_channelsKey);
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is! Map) continue;
            final channel = ModelChannel.fromJson(Map<String, Object?>.from(item));
            if (channel.id.isEmpty || channel.name.isEmpty || channel.baseUrl.isEmpty || channel.model.isEmpty) {
              continue;
            }
            if (_channels.any((existing) => existing.id == channel.id)) continue;
            _channels.add(channel);
          }
        }
      } catch (_) {
        _channels.clear();
      }
    }
    if (_channels.isEmpty) _channels.add(kDefaultChannel);
    final savedActive = prefs.getString(_activeChannelKey);
    _activeId = savedActive != null && _channels.any((c) => c.id == savedActive) ? savedActive : _channels.first.id;
    await _persist();
    notifyListeners();
  }

  List<ModelChannel> get channels => List.unmodifiable(_channels);

  ModelChannel get activeChannel {
    for (final channel in _channels) {
      if (channel.id == _activeId) return channel;
    }
    return _channels.isEmpty ? kDefaultChannel : _channels.first;
  }

  Future<void> _persist() async {
    final prefs = await _prefsOrThrow();
    await prefs.setString(_channelsKey, jsonEncode([for (final channel in _channels) channel.toJson()]));
    await prefs.setString(_activeChannelKey, _activeId);
  }

  Future<String> apiKeyFor(String id) async {
    await ensureLoaded();
    return (await _storage.read(key: '$_keyPrefix$id')) ?? '';
  }

  Future<ModelChannel> resolveActiveChannel() async {
    await ensureLoaded();
    final channel = activeChannel;
    return channel.copyWith(apiKey: await apiKeyFor(channel.id));
  }

  Future<void> setActive(String id) async {
    await ensureLoaded();
    if (id == _activeId || !_channels.any((channel) => channel.id == id)) return;
    _activeId = id;
    await _persist();
    notifyListeners();
  }

  Future<void> upsertChannel(ModelChannel channel, {String? apiKey}) async {
    await ensureLoaded();
    if (apiKey != null) {
      final key = apiKey.trim();
      if (key.isEmpty) {
        await _storage.delete(key: '$_keyPrefix${channel.id}');
      } else {
        await _storage.write(key: '$_keyPrefix${channel.id}', value: key);
      }
    }
    final index = _channels.indexWhere((item) => item.id == channel.id);
    if (index == -1) {
      _channels.add(channel);
    } else {
      _channels[index] = channel;
    }
    await _persist();
    notifyListeners();
  }

  Future<void> deleteChannel(String id) async {
    await ensureLoaded();
    if (_channels.length <= 1 || !_channels.any((channel) => channel.id == id)) return;
    _channels.removeWhere((channel) => channel.id == id);
    if (_activeId == id) _activeId = _channels.first.id;
    await _storage.delete(key: '$_keyPrefix$id');
    await _persist();
    notifyListeners();
  }
}
