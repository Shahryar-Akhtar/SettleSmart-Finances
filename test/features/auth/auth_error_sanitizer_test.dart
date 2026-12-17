import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';

String cleanAuthErrorMessage(dynamic error) {
  if (error == null) return 'An unexpected error occurred. Please try again.';

  String msg = error.toString();

  // Extract nested JSON message if present: e.g. {"code":"unexpected_failure","message":"Error sending confirmation email"}
  try {
    final startIndex = msg.indexOf('{');
    final endIndex = msg.lastIndexOf('}');
    if (startIndex != -1 && endIndex > startIndex) {
      final jsonStr = msg.substring(startIndex, endIndex + 1);
      final decoded = jsonDecode(jsonStr);
      if (decoded is Map) {
        if (decoded['message'] != null) {
          msg = decoded['message'].toString();
        } else if (decoded['error_description'] != null) {
          msg = decoded['error_description'].toString();
        } else if (decoded['msg'] != null) {
          msg = decoded['msg'].toString();
        }
      }
    }
  } catch (_) {}

  final lower = msg.toLowerCase();

  if (lower.contains('error sending confirmation email') ||
      lower.contains('unexpected_failure') ||
      lower.contains('error sending confirmation')) {
    return 'Unable to send confirmation email. Please check your Supabase SMTP settings or disable email confirmation in the Supabase dashboard.';
  }
  if (lower.contains('user already registered') ||
      lower.contains('already registered') ||
      lower.contains('user already exists')) {
    return 'An account with this email already exists. Please sign in instead.';
  }
  if (lower.contains('invalid login credentials') ||
      lower.contains('invalid credentials') ||
      lower.contains('invalid email or password')) {
    return 'Invalid email or password. Please try again.';
  }
  if (lower.contains('email not confirmed')) {
    return 'Email not confirmed. Please check your inbox or verify your account.';
  }
  if (lower.contains('password should be at least') ||
      lower.contains('password must be at least')) {
    return 'Password must be at least 6 characters long.';
  }
  if (lower.contains('rate limit') ||
      lower.contains('too many requests') ||
      lower.contains('over_email_send_rate_limit')) {
    return 'Too many attempts. Please wait a few minutes before trying again.';
  }
  if (lower.contains('network_error') ||
      lower.contains('socketexception') ||
      lower.contains('clientexception') ||
      lower.contains('failed host lookup')) {
    return 'No internet connection. Please check your connection and try again.';
  }

  // Strip class prefixes if any remain
  if (msg.contains('message:')) {
    final match = RegExp(r'message:\s*"?([^",\)]+)"?').firstMatch(msg);
    if (match != null && match.group(1) != null) {
      return match.group(1)!;
    }
  }

  return msg;
}

void main() {
  group('Auth error message sanitizer tests', () {
    test('Cleans AuthRetryableFetchException with confirmation email 500 error', () {
      const rawError = 'AuthRetryableFetchException(message: {"code":"unexpected_failure","message":"Error sending confirmation email"}, statusCode: 500)';
      final cleaned = cleanAuthErrorMessage(rawError);
      expect(cleaned, 'Unable to send confirmation email. Please check your Supabase SMTP settings or disable email confirmation in the Supabase dashboard.');
    });

    test('Cleans duplicate user error', () {
      const rawError = 'AuthException(message: User already registered, statusCode: 400)';
      final cleaned = cleanAuthErrorMessage(rawError);
      expect(cleaned, 'An account with this email already exists. Please sign in instead.');
    });

    test('Cleans short password error', () {
      const rawError = 'AuthException(message: Password should be at least 6 characters, statusCode: 422)';
      final cleaned = cleanAuthErrorMessage(rawError);
      expect(cleaned, 'Password must be at least 6 characters long.');
    });

    test('Cleans network error', () {
      const rawError = 'ClientException: Failed host lookup: bfodpbxfsktwcvlyawbx.supabase.co';
      final cleaned = cleanAuthErrorMessage(rawError);
      expect(cleaned, 'No internet connection. Please check your connection and try again.');
    });
  });
}
