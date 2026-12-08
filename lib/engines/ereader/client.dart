/// The only file in the e-reader engine that makes HTTP calls.
/// Plain Dart (package:http, no Flutter).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../common/client_types.dart';

export '../common/client_types.dart';

const ereaderBaseUrl = 'https://ereaders.samsaadhanii.in/books/data/books';

/// Longer than the other engines': a book's analysis file is up to 33 MB
/// before the server compresses it.
const ereaderTimeout = Duration(seconds: 60);

/// What the engine needs from the network. Tests replace it with a fake that
/// reads saved files.
abstract interface class EreaderClient {
  /// GETs the file at [path], e.g. `['लीलावती', 'analysis.json']`. Throws
  /// [UnreachableException] on a timeout or connection error; any HTTP status
  /// is returned as is (404: no such file).
  Future<ClientResponse> get(List<String> path);
}

class HttpEreaderClient implements EreaderClient {
  HttpEreaderClient({http.Client? client, this.baseUrl = ereaderBaseUrl})
      : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;

  @override
  Future<ClientResponse> get(List<String> path) async {
    final uri =
        Uri.parse('$baseUrl/${path.map(Uri.encodeComponent).join('/')}');
    try {
      final response = await _client.get(uri).timeout(ereaderTimeout);
      return ClientResponse(response.statusCode,
          utf8.decode(response.bodyBytes, allowMalformed: true));
    } on TimeoutException {
      throw UnreachableException('timeout after ${ereaderTimeout.inSeconds} s');
    } on SocketException catch (e) {
      throw UnreachableException('socket error: ${e.message}');
    } on HandshakeException catch (e) {
      throw UnreachableException('TLS error: ${e.message}');
    } on http.ClientException catch (e) {
      throw UnreachableException('connection error: ${e.message}');
    }
  }
}
