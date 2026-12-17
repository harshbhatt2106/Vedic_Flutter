import 'api_exception.dart';

/// The single place every screen should go through to turn a caught error into
/// text shown to the user. An [ApiException]'s message is already written to be
/// user-facing (the backend's GlobalExceptionHandler guarantees this, and the
/// client's own connectivity/timeout messages are hand-written too) - that case
/// is passed through as-is. Anything else (a null check, a type error, a parsing
/// bug, ...) is a defect, not something the user caused, so its raw Dart
/// runtime text (e.g. "type 'Null' is not a subtype of type 'String'") must
/// never reach the screen - this returns a generic, friendly fallback instead.
String friendlyErrorMessage(Object error) =>
    error is ApiException ? error.message : 'Something went wrong. Please try again.';
