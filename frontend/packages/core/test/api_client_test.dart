import 'dart:convert';
import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers every request with [status] and [body] (no Content-Type when the body is empty, like Spring's 204).
class _Server implements HttpClientAdapter {
  _Server(this.status, [this.body = '']);
  final int status;
  final String body;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async =>
      ResponseBody.fromString(body, status,
          headers: body.isEmpty ? {} : {Headers.contentTypeHeader: [Headers.jsonContentType]});

  @override
  void close({bool force = false}) {}
}

ApiClient client(int status, [String body = '']) =>
    ApiClient(dio: Dio(BaseOptions(baseUrl: 'http://api'))..httpClientAdapter = _Server(status, body), auth: GoTrueClient(url: 'http://auth'));

void main() {
  test('204 No Content (every PUT and DELETE) is a success, not a crash', () async {
    expect(await client(204).put('/blocks/1', {'name': 'B'}), isEmpty);
    expect(await client(204).delete('/flats/1'), isEmpty);
  });

  test('a JSON body is returned as a map', () async {
    expect(await client(201, jsonEncode({'id': 'x'})).post('/flats', {}), {'id': 'x'});
  });

  test('an API error becomes ApiFailure with its message', () async {
    await expectLater(client(409, jsonEncode({'code': 'BLOCK_HAS_FLATS', 'message': 'Move them'})).delete('/blocks/1'),
        throwsA(isA<ApiFailure>().having((e) => e.code, 'code', 'BLOCK_HAS_FLATS')));
  });
}
