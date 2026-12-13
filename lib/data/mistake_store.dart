import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/mistake.dart';
import 'mistake_repository.dart';

export '../models/mistake.dart';

class MistakeStore extends ChangeNotifier {
  MistakeStore(
    this.file, {
    this.serverUrl = _defaultEndpoint,
    this.syncToken = _defaultToken,
  });

  static const channel = MethodChannel('learnloop/storage');
  static const _defaultEndpoint = String.fromEnvironment(
    'LEARNLOOP_SERVER',
    defaultValue: 'http://10.0.2.2:8765',
  );
  static const _defaultToken = String.fromEnvironment(
    'LEARNLOOP_TOKEN',
    defaultValue: 'learnloop-local-demo',
  );

  final File file;
  late final _repository = MistakeRepository(file);
  final String serverUrl;
  final String syncToken;
  Map<String, Mistake> _records = {};
  Map<String, Map<String, dynamic>> _pending = {};
  bool busy = false;
  String? message;

  List<Mistake> get records =>
      _records.values.toList()..sort((a, b) => a.due.compareTo(b.due));
  List<Mistake> get due =>
      records.where((record) => !record.due.isAfter(DateTime.now())).toList();
  int get pendingCount => _pending.length;

  static Future<MistakeStore> open() async {
    final directory = await channel.invokeMethod<String>('directory');
    if (directory == null) {
      throw StateError('The app storage path is unavailable.');
    }
    final store = MistakeStore(File('$directory/learnloop.json'));
    final data = await store._repository.load();
    if (data != null) {
      store._records = _parse(data['records'] as List);
      store._pending = (data['pending'] as Map<String, dynamic>).map(
        (key, value) => MapEntry(key, Map<String, dynamic>.from(value as Map)),
      );
    }
    return store;
  }

  static Map<String, Mistake> _parse(List rows) => {
    for (final row in rows)
      row['id'] as String: Mistake.fromJson(row as Map<String, dynamic>),
  };

  Future<void> _persist(
    Map<String, Mistake> records,
    Map<String, Map<String, dynamic>> pending,
  ) async {
    await _repository.save({
      'records': records.values.map((record) => record.toJson()).toList(),
      'pending': pending,
    });
    _records = records;
    _pending = pending;
  }

  Future<bool> _run(Future<void> Function() action, String failure) async {
    if (busy) return false;
    busy = true;
    message = null;
    notifyListeners();
    try {
      await action();
      return true;
    } catch (_) {
      message = failure;
      return false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> _change(String id, Mistake? record) async {
    final records = {..._records};
    if (record == null) {
      records.remove(id);
    } else {
      records[id] = record;
    }
    await _persist(records, {
      ..._pending,
      id: record?.toJson() ?? {'id': id, 'deleted': true},
    });
  }

  Future<bool> save(
    Mistake? old,
    String prompt,
    String correction,
    String subject,
  ) {
    final id =
        old?.id ??
        List.generate(
          16,
          (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
        ).join();
    final record = Mistake(
      id,
      prompt,
      correction,
      subject,
      old?.reviews ?? 0,
      old?.due ?? DateTime.now(),
    );
    return _run(() => _change(id, record), 'Could not save the mistake.');
  }

  Future<bool> delete(Mistake record) =>
      _run(() => _change(record.id, null), 'Could not delete the mistake.');

  Future<bool> review(Mistake record, bool remembered) {
    final delay = remembered
        ? const Duration(days: 3)
        : const Duration(minutes: 10);
    final next = Mistake(
      record.id,
      record.prompt,
      record.correction,
      record.subject,
      record.reviews + 1,
      DateTime.now().add(delay),
    );
    return _run(() => _change(record.id, next), 'Could not save the review.');
  }

  Future<bool> sync({bool usb = false}) => _run(() async {
    final endpoint = usb ? 'http://127.0.0.1:8765' : serverUrl;
    final rows = await _repository.push(
      Uri.parse('$endpoint/sync'),
      syncToken,
      _pending.values.toList(),
    );
    await _persist(_parse(rows), {});
    message = 'Sync complete.';
  }, 'Sync unavailable. Your local records are still available.');
}

