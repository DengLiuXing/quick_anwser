import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'prompt_tasks.dart';

class SettingsStore extends ChangeNotifier {
  static const String autoOpenDrawerKey = 'quick_answer.auto_open_drawer';
  static const String promptTasksKey = 'quick_answer.prompt_tasks.v1';

  SharedPreferences? _prefs;
  bool _autoOpenDrawer = true;
  List<PromptTask> _promptTasks = List.of(kDefaultPromptTasks);

  bool get autoOpenDrawer => _autoOpenDrawer;
  List<PromptTask> get promptTasks => List.unmodifiable(_promptTasks);

  Future<void> load() async {
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    _prefs = prefs;
    _autoOpenDrawer = prefs.getBool(autoOpenDrawerKey) ?? true;
    _promptTasks = _decodePromptTasks(prefs.getString(promptTasksKey));
    notifyListeners();
  }

  List<PromptTask> _decodePromptTasks(String? raw) {
    if (raw == null) return List.of(kDefaultPromptTasks);
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return List.of(kDefaultPromptTasks);
      final tasks = <PromptTask>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        final map = Map<String, Object?>.from(item);
        if (map['manualInput'] == true || map['id'] == 'custom') continue;
        final task = PromptTask.fromJson(map);
        if (task.id.isEmpty || task.name.trim().isEmpty) continue;
        if (tasks.any((existing) => existing.id == task.id)) continue;
        tasks.add(upgradeLegacyPromptTask(task));
      }
      return tasks;
    } catch (_) {
      return List.of(kDefaultPromptTasks);
    }
  }

  Future<SharedPreferences> _prefsOrThrow() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  Future<void> _savePromptTasks() async {
    final prefs = await _prefsOrThrow();
    await prefs.setString(
      promptTasksKey,
      jsonEncode([for (final task in _promptTasks) task.toJson()]),
    );
  }

  Future<void> setAutoOpenDrawer(bool value) async {
    if (_autoOpenDrawer == value) return;
    _autoOpenDrawer = value;
    notifyListeners();
    final prefs = await _prefsOrThrow();
    await prefs.setBool(autoOpenDrawerKey, value);
  }

  Future<void> upsertPromptTask(PromptTask task) async {
    final index = _promptTasks.indexWhere((item) => item.id == task.id);
    final next = List<PromptTask>.of(_promptTasks);
    if (index == -1) {
      next.add(task);
    } else {
      next[index] = task;
    }
    _promptTasks = next;
    notifyListeners();
    await _savePromptTasks();
  }

  Future<void> deletePromptTask(String id) async {
    if (!_promptTasks.any((item) => item.id == id)) return;
    _promptTasks = [
      for (final task in _promptTasks)
        if (task.id != id) task,
    ];
    notifyListeners();
    await _savePromptTasks();
  }

  Future<void> restoreDefaultPromptTasks() async {
    _promptTasks = List.of(kDefaultPromptTasks);
    notifyListeners();
    await _savePromptTasks();
  }
}
