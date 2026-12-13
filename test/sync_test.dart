import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:learnloop/data/mistake_store.dart';

void main() {
  test(
    'Failed sync retains changes and a successful retry clears them',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'learnloop-sync-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));

      const token = 'test-token';
      var reject = true;
      final requests = <List<dynamic>>[];
      final receivedTokens = <String?>[];
      server.listen((request) async {
        receivedTokens.add(
          request.headers.value(HttpHeaders.authorizationHeader),
        );
        final body = jsonDecode(
          await utf8.decoder.bind(request).join(),
        ) as Map<String, dynamic>;
        final changes = body['changes'] as List;
        requests.add(changes);
        request.response.statusCode = reject ? 503 : 200;
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'records': changes}));
        await request.response.close();
      });

      final store = MistakeStore(
        File('${directory.path}/learnloop.json'),
        serverUrl: 'http://127.0.0.1:${server.port}',
        syncToken: token,
      );
      expect(
        await store.save(
          null,
          'Order of operations',
          'Multiply before adding',
          'Math',
        ),
        isTrue,
      );
      expect(await store.sync(), isFalse);
      expect(store.pendingCount, 1);

      reject = false;
      expect(await store.sync(), isTrue);
      expect(store.pendingCount, 0);
      expect(store.records.single.subject, 'Math');
      expect(receivedTokens, ['Bearer test-token', 'Bearer test-token']);
      expect(requests.last, requests.first);
    },
  );
}
