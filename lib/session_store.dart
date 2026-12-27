import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'models.dart';

typedef DirectoryProvider = Future<Directory> Function();

const String kInterruptedMessage = '应用已关闭，识别中断';

String _join(String base, String name) => base.endsWith('/') ? '$base$name' : '$base/$name';

class SessionStore extends ChangeNotifier {
  SessionStore({DirectoryProvider? directoryProvider})
      : _directoryProvider = directoryProvider ?? getApplicationDocumentsDirectory;

  final DirectoryProvider _directoryProvider;
  final List<Session> _sessions = [];
  final Set<String> _deletedSessionIds = {};
  final Map<String, Future<void>> _pendingSaves = {};
  Directory? _root;
  Future<void>? _initFuture;
  int _sessionSequence = 0;
  int _shotSequence = 0;

  Future<void> init() => _initFuture ??= _init();

  Future<void> _init() async {
    final base = await _directoryProvider();
    final root = Directory(_join(base.path, 'sessions'));
    await root.create(recursive: true);
    _root = root;
    await _loadSessions();
    notifyListeners();
  }

  List<Session> get sessions => List.unmodifiable(_sessions);

  Session beginSession(PromptChoice choice) {
    final now = DateTime.now();
    final session = Session(
      id: '${now.microsecondsSinceEpoch}-${_sessionSequence++}',
      createdAt: now,
      promptName: choice.taskName,
      prompt: choice.prompt,
    );
    _sessions.insert(0, session);
    notifyListeners();
    return session;
  }

  Future<Shot> addShot(Session session, {required Uint8List image}) async {
    if (_deletedSessionIds.contains(session.id)) throw StateError('会话已删除');
    final root = _root;
    if (root == null) throw StateError('SessionStore 尚未初始化');
    final now = DateTime.now();
    final id = '${now.microsecondsSinceEpoch}-${_shotSequence++}';
    final shot = Shot(
      id: id,
      createdAt: now,
      imageFile: '$id.jpg',
      status: ShotStatus.pending,
    );
    final dir = Directory(_join(root.path, session.id));
    await dir.create(recursive: true);
    await File(_join(dir.path, shot.imageFile)).writeAsBytes(image, flush: true);
    session.shots.add(shot);
    if (!_sessions.contains(session)) {
      final index = _sessions.indexWhere((item) => !item.createdAt.isAfter(session.createdAt));
      if (index == -1) {
        _sessions.add(session);
      } else {
        _sessions.insert(index, session);
      }
    }
    notifyListeners();
    await _save(session);
    return shot;
  }

  Future<void> completeShot(Session session, Shot shot, String answer) async {
    if (_deletedSessionIds.contains(session.id)) return;
    if (shot.status != ShotStatus.pending) return;
    shot
      ..answer = answer
      ..error = null
      ..status = ShotStatus.done;
    notifyListeners();
    await _save(session);
  }

  void appendShotAnswer(Session session, Shot shot, String chunk) {
    if (_deletedSessionIds.contains(session.id)) return;
    if (shot.status != ShotStatus.pending || chunk.isEmpty) return;
    shot.answer = (shot.answer ?? '') + chunk;
    notifyListeners();
  }

  Future<void> failShot(Session session, Shot shot, String error) async {
    if (_deletedSessionIds.contains(session.id)) return;
    if (shot.status != ShotStatus.pending) return;
    shot
      ..answer = null
      ..error = error
      ..status = ShotStatus.error;
    notifyListeners();
    await _save(session);
  }

  Future<void> deleteSessions(Iterable<Session> targets) async {
    final ids = <String>{};
    for (final session in targets) {
      if (_deletedSessionIds.contains(session.id)) continue;
      ids.add(session.id);
    }
    if (ids.isEmpty) return;
    _deletedSessionIds.addAll(ids);
    _sessions.removeWhere((session) => ids.contains(session.id));
    notifyListeners();
    final root = _root;
    for (final id in ids) {
      final pending = _pendingSaves[id];
      if (pending != null) {
        try {
          await pending;
        } catch (_) {}
      }
      _pendingSaves.remove(id);
      if (root != null) await _deleteDir(Directory(_join(root.path, id)));
    }
  }

  Future<void> removeIfEmpty(Session session) async {
    if (session.shots.isNotEmpty) return;
    if (!_sessions.remove(session)) return;
    notifyListeners();
    final root = _root;
    if (root != null) await _deleteDir(Directory(_join(root.path, session.id)));
  }

  String? imagePath(Session session, Shot shot) {
    final root = _root;
    if (root == null || shot.imageFile.isEmpty) return null;
    return _join(_join(root.path, session.id), shot.imageFile);
  }

  Future<void> _loadSessions() async {
    final root = _root!;
    final loaded = <Session>[];
    await for (final entity in root.list()) {
      if (entity is! Directory) continue;
      final sessionFile = File(_join(entity.path, 'session.json'));
      try {
        if (!await sessionFile.exists()) continue;
        final decoded = jsonDecode(await sessionFile.readAsString());
        if (decoded is! Map) continue;
        final session = Session.fromJson(Map<String, Object?>.from(decoded));
        if (session.id.isEmpty) continue;
        if (session.shots.isEmpty) {
          await _deleteDir(entity);
          continue;
        }
        var changed = false;
        final rawShots = decoded['shots'];
        for (var i = 0; i < session.shots.length; i++) {
          final shot = session.shots[i];
          if (rawShots is List && i < rawShots.length && rawShots[i] is Map) {
            final raw = rawShots[i] as Map;
            final legacyOriginal = raw['originalFile'];
            if (legacyOriginal is String && legacyOriginal.isNotEmpty) {
              final originalFile = File(_join(entity.path, legacyOriginal));
              if (await originalFile.exists()) {
                final oldImage = shot.imageFile;
                shot.imageFile = legacyOriginal;
                if (oldImage.isNotEmpty && oldImage != legacyOriginal) {
                  try {
                    final oldFile = File(_join(entity.path, oldImage));
                    if (await oldFile.exists()) await oldFile.delete();
                  } catch (error) {
                    debugPrint('清理旧缩略图失败：$error');
                  }
                }
                changed = true;
              }
            }
          }
          if (shot.status == ShotStatus.pending) {
            shot
              ..status = ShotStatus.error
              ..error = kInterruptedMessage;
            changed = true;
          }
        }
        loaded.add(session);
        if (changed) await _writeSession(session);
      } catch (error) {
        debugPrint('读取会话失败：$error');
      }
    }
    loaded.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _sessions
      ..clear()
      ..addAll(loaded);
  }

  Future<void> _save(Session session) {
    final previous = _pendingSaves[session.id] ?? Future<void>.value();
    final next = () async {
      try {
        await previous;
      } catch (_) {}
      try {
        await _writeSession(session);
      } catch (error) {
        debugPrint('保存会话失败：$error');
      }
    }();
    _pendingSaves[session.id] = next;
    return next.whenComplete(() {
      if (identical(_pendingSaves[session.id], next)) {
        _pendingSaves.remove(session.id);
      }
    });
  }

  Future<void> _writeSession(Session session) async {
    final root = _root;
    if (root == null) return;
    if (_deletedSessionIds.contains(session.id)) return;
    final dir = Directory(_join(root.path, session.id));
    await dir.create(recursive: true);
    final file = File(_join(dir.path, 'session.json'));
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(jsonEncode(session.toJson()), flush: true);
    if (await file.exists()) await file.delete();
    await temp.rename(file.path);
  }

  Future<void> _deleteDir(Directory dir) async {
    try {
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (error) {
      debugPrint('清理会话目录失败：$error');
    }
  }
}
