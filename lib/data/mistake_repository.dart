import 'dart:convert';
import 'dart:io';

class MistakeRepository {
  const MistakeRepository(this.file);

  final File file;

  Future<Map<String, dynamic>?> load() async {
    if (!await file.exists()) return null;
    return jsonDecode(await file.readAsString()) as Map<String, dynamic>;
  }

  Future<void> save(Map<String, dynamic> snapshot) async {
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(jsonEncode(snapshot), flush: true);
    await temporary.rename(file.path);
  }

  Future<List<dynamic>> push(
    Uri uri,
    String token,
    List<Map<String, dynamic>> changes,
  ) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final request = await client.postUrl(uri);
      request.headers.contentType = ContentType.json;
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      final payload = utf8.encode(jsonEncode({'changes': changes}));
      request.contentLength = payload.length;
      request.add(payload);
      final response = await request.close().timeout(
        const Duration(seconds: 8),
      );
      if (response.statusCode != 200) {
        throw HttpException('Sync returned ${response.statusCode}', uri: uri);
      }
      final body = await utf8.decoder
          .bind(response)
          .join()
          .timeout(const Duration(seconds: 8));
      final data = jsonDecode(body) as Map<String, dynamic>;
      return data['records'] as List<dynamic>;
    } finally {
      client.close(force: true);
    }
  }
}
