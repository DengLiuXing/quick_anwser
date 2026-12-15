import 'package:flutter/foundation.dart';

class ApiLogEntry {
  ApiLogEntry({
    required this.startedAt,
    required this.finishedAt,
    required this.model,
    required this.effort,
    required this.promptChars,
    required this.imageBytes,
    required this.answerChars,
    required this.reasoningChars,
    required this.error,
  });

  final DateTime startedAt;
  final DateTime finishedAt;
  final String model;
  final String? effort;
  final int promptChars;
  final int imageBytes;
  final int answerChars;
  final int reasoningChars;
  final String? error;

  bool get ok => error == null;

  Duration get duration => finishedAt.difference(startedAt);
}

class ApiLogStore extends ChangeNotifier {
  static const int maxEntries = 100;

  final List<ApiLogEntry> _entries = [];

  List<ApiLogEntry> get entries => List.unmodifiable(_entries);

  void add(ApiLogEntry entry) {
    _entries.insert(0, entry);
    if (_entries.length > maxEntries) {
      _entries.removeRange(maxEntries, _entries.length);
    }
    notifyListeners();
  }

  void clear() {
    if (_entries.isEmpty) return;
    _entries.clear();
    notifyListeners();
  }
}
