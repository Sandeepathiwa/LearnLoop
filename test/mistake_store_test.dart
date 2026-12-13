import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnloop/data/mistake_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Offline changes survive reopening the local store', () async {
    final directory = await Directory.systemTemp.createTemp('learnloop-test-');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(MistakeStore.channel, (
      MethodCall call,
    ) async {
      expect(call.method, 'directory');
      return directory.path;
    });
    addTearDown(() async {
      messenger.setMockMethodCallHandler(MistakeStore.channel, null);
      await directory.delete(recursive: true);
    });

    final store = await MistakeStore.open();
    expect(
      await store.save(null, 'Sign error', 'Distribute the negative', 'Math'),
      isTrue,
    );
    final original = store.records.single;
    expect(store.due.single.id, original.id);

    expect(
      await store.save(original, 'Wrong sign', original.correction, 'Math'),
      isTrue,
    );
    expect(await store.review(store.records.single, true), isTrue);
    expect(store.due, isEmpty);

    final reopened = await MistakeStore.open();
    expect(reopened.records.single.prompt, 'Wrong sign');
    expect(reopened.records.single.reviews, 1);
    expect(reopened.pendingCount, 1);

    expect(await reopened.delete(reopened.records.single), isTrue);
    final afterDelete = await MistakeStore.open();
    expect(afterDelete.records, isEmpty);
    expect(afterDelete.pendingCount, 1);
  });
}
