import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import '../config/app_config.dart';
import '../errors/api_exception.dart';
import '../storage/session_store.dart';
import '../../features/auth/data/models/auth_models.dart';

class ApiClient {
  ApiClient({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;
  final SessionStore _sessionStore = SessionStore.instance;
  static const _timeout = Duration(seconds: 25);
  Future<bool>? _refreshInFlight;

  Future<Map<String, dynamic>> get(String path, {bool authenticated = false}) =>
      _request('GET', path, authenticated: authenticated);
  Future<Map<String, dynamic>> post(String path,
          {required Map<String, dynamic> body, bool authenticated = false}) =>
      _request('POST', path, body: body, authenticated: authenticated);
  Future<Map<String, dynamic>> patch(String path,
          {required Map<String, dynamic> body, bool authenticated = false}) =>
      _request('PATCH', path, body: body, authenticated: authenticated);
  Future<Map<String, dynamic>> put(String path,
          {required Map<String, dynamic> body, bool authenticated = false}) =>
      _request('PUT', path, body: body, authenticated: authenticated);
  Future<Map<String, dynamic>> delete(String path,
          {Map<String, dynamic>? body, bool authenticated = false}) =>
      _request('DELETE', path, body: body, authenticated: authenticated);
  Future<Map<String, dynamic>> postMultipart(
    String path, {
    required Map<String, String> fields,
    bool authenticated = false,
    bool retryAfterRefresh = true,
  }) async {
    try {
      final request = http.MultipartRequest('POST', AppConfig.endpoint(path))
        ..headers['Accept'] = 'application/json'
        ..fields.addAll(fields);
      final token = _sessionStore.current?.accessToken;
      if (authenticated && token != null && token.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $token';
      }
      final streamed = await _client.send(request).timeout(_timeout);
      final response =
          await http.Response.fromStream(streamed).timeout(_timeout);
      if (response.statusCode == 401 &&
          authenticated &&
          retryAfterRefresh &&
          !path.startsWith('/auth/')) {
        if (await _refreshSession()) {
          return await postMultipart(path,
              fields: fields, authenticated: true, retryAfterRefresh: false);
        }
        await _sessionStore.clear();
        throw const ApiException(
            message: 'Your session has expired. Please sign in again.',
            statusCode: 401);
      }
      final dynamic decoded = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw ApiException(
            message: 'The server returned an unexpected response.',
            statusCode: response.statusCode);
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = decoded['message']?.toString().trim();
        throw ApiException(
          message: message?.isNotEmpty == true
              ? message!
              : _fallbackMessage(response.statusCode),
          statusCode: response.statusCode,
          validationErrors: _readValidationErrors(decoded['errors']),
        );
      }
      return decoded;
    } on ApiException {
      rethrow;
    } on ApiConfigurationException catch (error) {
      throw ApiException(message: error.message);
    } on TimeoutException {
      throw const ApiException(
          message:
              'The request timed out. Check your connection and try again.');
    } on FormatException {
      throw const ApiException(
          message: 'The server returned an unreadable response.');
    } catch (_) {
      throw const ApiException(
          message:
              'Unable to connect to VedicVivah. Check your internet connection and API address.');
    }
  }

  /// Mirrors IApiClient.PostMultipartAuthenticatedAsync — a single multipart
  /// request carrying both text [fields] and an optional file, used by
  /// AdminMentorService.CreateAsync (fields + an optional Photo file in one
  /// POST to /admin/mentors). [bytes] is omitted (or empty) when no photo
  /// was chosen, matching MAUI's optional-photo create flow.
  Future<Map<String, dynamic>> postMultipartWithOptionalFile(
    String path, {
    required Map<String, String> fields,
    Uint8List? bytes,
    String? filename,
    String fieldName = 'Photo',
    bool authenticated = false,
    bool retryAfterRefresh = true,
  }) async {
    try {
      final request = http.MultipartRequest('POST', AppConfig.endpoint(path))
        ..headers['Accept'] = 'application/json'
        ..fields.addAll(fields);
      if (bytes != null && bytes.isNotEmpty && filename != null) {
        final extension = filename.split('.').last.toLowerCase();
        final mediaType = switch (extension) {
          'jpg' || 'jpeg' => MediaType('image', 'jpeg'),
          'png' => MediaType('image', 'png'),
          'webp' => MediaType('image', 'webp'),
          _ => MediaType('application', 'octet-stream'),
        };
        request.files.add(http.MultipartFile.fromBytes(fieldName, bytes,
            filename: filename, contentType: mediaType));
      }
      final token = _sessionStore.current?.accessToken;
      if (authenticated && token != null && token.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $token';
      }
      final streamed = await _client.send(request).timeout(_timeout);
      final response =
          await http.Response.fromStream(streamed).timeout(_timeout);
      if (response.statusCode == 401 &&
          authenticated &&
          retryAfterRefresh &&
          !path.startsWith('/auth/')) {
        if (await _refreshSession()) {
          return await postMultipartWithOptionalFile(path,
              fields: fields,
              bytes: bytes,
              filename: filename,
              fieldName: fieldName,
              authenticated: true,
              retryAfterRefresh: false);
        }
        await _sessionStore.clear();
        throw const ApiException(
            message: 'Your session has expired. Please sign in again.',
            statusCode: 401);
      }
      final dynamic decoded = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw ApiException(
            message: 'The server returned an unexpected response.',
            statusCode: response.statusCode);
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = decoded['message']?.toString().trim();
        throw ApiException(
          message: message?.isNotEmpty == true
              ? message!
              : _fallbackMessage(response.statusCode),
          statusCode: response.statusCode,
          validationErrors: _readValidationErrors(decoded['errors']),
        );
      }
      return decoded;
    } on ApiException {
      rethrow;
    } on ApiConfigurationException catch (error) {
      throw ApiException(message: error.message);
    } on TimeoutException {
      throw const ApiException(
          message:
              'The request timed out. Check your connection and try again.');
    } on FormatException {
      throw const ApiException(
          message: 'The server returned an unreadable response.');
    } catch (_) {
      throw const ApiException(
          message:
              'Unable to connect to VedicVivah. Check your internet connection and API address.');
    }
  }

  Future<Map<String, dynamic>> postMultipartFile(
    String path, {
    required Uint8List bytes,
    required String filename,
    String fieldName = 'photo',
    bool authenticated = false,
    bool retryAfterRefresh = true,
  }) async {
    try {
      final extension = filename.split('.').last.toLowerCase();
      final mediaType = switch (extension) {
        'jpg' || 'jpeg' => MediaType('image', 'jpeg'),
        'png' => MediaType('image', 'png'),
        'webp' => MediaType('image', 'webp'),
        'mp4' => MediaType('video', 'mp4'),
        'mov' => MediaType('video', 'quicktime'),
        'webm' => MediaType('video', 'webm'),
        _ => MediaType('application', 'octet-stream')
      };
      final request = http.MultipartRequest('POST', AppConfig.endpoint(path))
        ..headers['Accept'] = 'application/json'
        ..files.add(http.MultipartFile.fromBytes(fieldName, bytes,
            filename: filename, contentType: mediaType));
      final token = _sessionStore.current?.accessToken;
      if (authenticated && token != null && token.isNotEmpty)
        request.headers['Authorization'] = 'Bearer $token';
      final streamed = await _client.send(request).timeout(_timeout);
      final response =
          await http.Response.fromStream(streamed).timeout(_timeout);
      if (response.statusCode == 401 &&
          authenticated &&
          retryAfterRefresh &&
          !path.startsWith('/auth/')) {
        if (await _refreshSession())
          return await postMultipartFile(path,
              bytes: bytes,
              filename: filename,
              fieldName: fieldName,
              authenticated: true,
              retryAfterRefresh: false);
        await _sessionStore.clear();
        throw const ApiException(
            message: 'Your session has expired. Please sign in again.',
            statusCode: 401);
      }
      final dynamic decoded = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>)
        throw ApiException(
            message: 'The server returned an unexpected response.',
            statusCode: response.statusCode);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = decoded['message']?.toString().trim();
        throw ApiException(
            message: message?.isNotEmpty == true
                ? message!
                : _fallbackMessage(response.statusCode),
            statusCode: response.statusCode,
            validationErrors: _readValidationErrors(decoded['errors']));
      }
      return decoded;
    } on ApiException {
      rethrow;
    } on ApiConfigurationException catch (e) {
      throw ApiException(message: e.message);
    } on TimeoutException {
      throw const ApiException(
          message:
              'The request timed out. Check your connection and try again.');
    } on FormatException {
      throw const ApiException(
          message: 'The server returned an unreadable response.');
    } catch (_) {
      throw const ApiException(
          message:
              'Unable to upload the photo. Check your connection and try again.');
    }
  }

  Future<Map<String, dynamic>> putMultipartFile(
    String path, {
    required Uint8List bytes,
    required String filename,
    String fieldName = 'photo',
    bool authenticated = false,
    bool retryAfterRefresh = true,
  }) async {
    try {
      final extension = filename.split('.').last.toLowerCase();
      final mediaType = switch (extension) {
        'jpg' || 'jpeg' => MediaType('image', 'jpeg'),
        'png' => MediaType('image', 'png'),
        'webp' => MediaType('image', 'webp'),
        'mp4' => MediaType('video', 'mp4'),
        'mov' => MediaType('video', 'quicktime'),
        'webm' => MediaType('video', 'webm'),
        _ => MediaType('application', 'octet-stream')
      };
      final request = http.MultipartRequest('PUT', AppConfig.endpoint(path))
        ..headers['Accept'] = 'application/json'
        ..files.add(http.MultipartFile.fromBytes(fieldName, bytes,
            filename: filename, contentType: mediaType));
      final token = _sessionStore.current?.accessToken;
      if (authenticated && token != null && token.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $token';
      }
      final streamed = await _client.send(request).timeout(_timeout);
      final response =
          await http.Response.fromStream(streamed).timeout(_timeout);
      if (response.statusCode == 401 &&
          authenticated &&
          retryAfterRefresh &&
          !path.startsWith('/auth/')) {
        if (await _refreshSession()) {
          return await putMultipartFile(path,
              bytes: bytes,
              filename: filename,
              fieldName: fieldName,
              authenticated: true,
              retryAfterRefresh: false);
        }
        await _sessionStore.clear();
        throw const ApiException(
            message: 'Your session has expired. Please sign in again.',
            statusCode: 401);
      }
      final dynamic decoded = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw ApiException(
            message: 'The server returned an unexpected response.',
            statusCode: response.statusCode);
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = decoded['message']?.toString().trim();
        throw ApiException(
            message: message?.isNotEmpty == true
                ? message!
                : _fallbackMessage(response.statusCode),
            statusCode: response.statusCode,
            validationErrors: _readValidationErrors(decoded['errors']));
      }
      return decoded;
    } on ApiException {
      rethrow;
    } on ApiConfigurationException catch (e) {
      throw ApiException(message: e.message);
    } on TimeoutException {
      throw const ApiException(
          message:
              'The request timed out. Check your connection and try again.');
    } on FormatException {
      throw const ApiException(
          message: 'The server returned an unreadable response.');
    } catch (_) {
      throw const ApiException(
          message:
              'Unable to upload the photo. Check your connection and try again.');
    }
  }

  Future<Uint8List> getBytes(String path,
      {bool authenticated = false, bool retryAfterRefresh = true}) async {
    final headers = <String, String>{'Accept': '*/*'};
    final token = _sessionStore.current?.accessToken;
    if (authenticated && token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    try {
      final response = await _client
          .get(AppConfig.endpoint(path), headers: headers)
          .timeout(_timeout);
      if (response.statusCode == 401 &&
          authenticated &&
          retryAfterRefresh &&
          !path.startsWith('/auth/')) {
        if (await _refreshSession()) {
          return await getBytes(path, authenticated: true, retryAfterRefresh: false);
        }
        await _sessionStore.clear();
        throw const ApiException(
            message: 'Your session has expired. Please sign in again.',
            statusCode: 401);
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        String? message;
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map<String, dynamic>)
            message = decoded['message']?.toString();
        } catch (_) {
          // Binary endpoints may return non-JSON error bodies.
        }
        throw ApiException(
          message: message?.trim().isNotEmpty == true
              ? message!.trim()
              : _fallbackMessage(response.statusCode),
          statusCode: response.statusCode,
        );
      }
      return response.bodyBytes;
    } on ApiException {
      rethrow;
    } on ApiConfigurationException catch (e) {
      throw ApiException(message: e.message);
    } on TimeoutException {
      throw const ApiException(
          message:
              'The request timed out. Check your connection and try again.');
    } catch (_) {
      throw const ApiException(
          message: 'Unable to load this file from VedicVivah.');
    }
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    required bool authenticated,
    bool retryAfterRefresh = true,
  }) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json'
    };
    final token = _sessionStore.current?.accessToken;
    if (authenticated && token != null && token.isNotEmpty)
      headers['Authorization'] = 'Bearer $token';
    try {
      final request = http.Request(method, AppConfig.endpoint(path))
        ..headers.addAll(headers);
      if (body != null) request.body = jsonEncode(body);
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(_timeout);
      if (response.statusCode == 401 &&
          authenticated &&
          retryAfterRefresh &&
          !path.startsWith('/auth/')) {
        if (await _refreshSession())
          return await _request(method, path,
              body: body, authenticated: true, retryAfterRefresh: false);
        await _sessionStore.clear();
        throw const ApiException(
            message: 'Your session has expired. Please sign in again.',
            statusCode: 401);
      }
      final dynamic decoded = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>)
        throw ApiException(
            message: 'The server returned an unexpected response.',
            statusCode: response.statusCode);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = decoded['message']?.toString().trim();
        throw ApiException(
            message: message?.isNotEmpty == true
                ? message!
                : _fallbackMessage(response.statusCode),
            statusCode: response.statusCode,
            validationErrors: _readValidationErrors(decoded['errors']));
      }
      return decoded;
    } on ApiException {
      rethrow;
    } on ApiConfigurationException catch (e) {
      throw ApiException(message: e.message);
    } on TimeoutException {
      throw const ApiException(
          message:
              'The request timed out. Check your connection and try again.',
          kind: ApiFailureKind.timeout);
    } on FormatException {
      throw const ApiException(
          message: 'The server returned an unreadable response.');
    } catch (_) {
      throw const ApiException(
          message:
              'Unable to connect to VedicVivah. Check your internet connection and API address.',
          kind: ApiFailureKind.connectivity);
    }
  }

  Future<String?> getValidAccessToken() async {
    final session = _sessionStore.current;
    if (session == null) return null;
    final now = DateTime.now().toUtc();
    if (!session.expiresAtUtc.isAfter(now.add(const Duration(seconds: 30)))) {
      final refreshed = await _refreshSession();
      if (!refreshed) {
        if (!session.expiresAtUtc.isAfter(now)) {
          await _sessionStore.clear();
          return null;
        }
      }
    }
    return _sessionStore.current?.accessToken;
  }

  Future<bool> _refreshSession() {
    final active = _refreshInFlight;
    if (active != null) return active;
    final future = _performRefresh();
    _refreshInFlight = future;
    return future.whenComplete(() => _refreshInFlight = null);
  }

  Future<bool> _performRefresh() async {
    final session = _sessionStore.current;
    if (session == null ||
        !session.refreshTokenExpiresAtUtc.isAfter(DateTime.now().toUtc()))
      return false;
    try {
      final response = await _client
          .post(AppConfig.endpoint('/auth/refresh'),
              headers: const {
                'Accept': 'application/json',
                'Content-Type': 'application/json'
              },
              body: jsonEncode({'refreshToken': session.refreshToken}))
          .timeout(_timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) return false;
      final payload = jsonDecode(response.body);
      if (payload is! Map<String, dynamic> || payload['success'] != true)
        return false;
      await _sessionStore.update(AuthSession.fromResponse(payload));
      return true;
    } catch (_) {
      return false;
    }
  }

  Map<String, List<String>> _readValidationErrors(dynamic raw) {
    if (raw is! Map) return const {};
    final result = <String, List<String>>{};
    for (final e in raw.entries) {
      if (e.value is List) {
        result[e.key.toString()] =
            (e.value as List).map((v) => v.toString()).toList();
      } else if (e.value != null) {
        result[e.key.toString()] = [e.value.toString()];
      }
    }
    return result;
  }

  String _fallbackMessage(int status) {
    if (status == 401) return 'Invalid credentials or an expired session.';
    if (status == 409)
      return 'This request conflicts with existing account data. Please review and try again.';
    if (status == 429) return 'Too many attempts. Please wait and try again.';
    if (status >= 500)
      return 'Something went wrong on the server. Please try again.';
    return 'Request failed ($status). Please try again.';
  }

  void close() => _client.close();
}
