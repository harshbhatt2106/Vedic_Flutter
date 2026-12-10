/// Distinguishes why a request failed, independent of [ApiException.message]
/// text, so a screen can show its own exact wording for the connectivity
/// cases (mirroring MAUI's per-page catch blocks for HttpRequestException vs.
/// TaskCanceledException) while still showing the backend's own message
/// verbatim for [server] failures.
enum ApiFailureKind { server, timeout, connectivity }

class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode = 0,
    this.validationErrors = const {},
    this.kind = ApiFailureKind.server,
  });

  final String message;
  final int statusCode;
  final Map<String, List<String>> validationErrors;
  final ApiFailureKind kind;

  @override
  String toString() => message;
}
