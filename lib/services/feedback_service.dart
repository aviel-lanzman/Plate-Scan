import 'dart:async';
import 'dart:convert';
import 'dart:io' show IOException;

import 'package:http/http.dart' as http;

/// What the owner's feedback inbox accepts in the `kind` field.
enum FeedbackKind {
  suggestion('suggestion'),
  bug('bug'),
  question('question'),
  other('other');

  const FeedbackKind(this.wire);

  final String wire;
}

enum FeedbackOutcome { sent, rateLimited, failed }

/// Limits of the inbox endpoint (spec: message 1..4000 after trimming,
/// contact at most 200).
const feedbackMessageMaxLength = 4000;
const feedbackContactMaxLength = 200;

const _appId = 'plate-scan';
const _httpCreated = 201;
const _httpTooManyRequests = 429;

/// Builds the request body: trims both texts and leaves out an empty contact.
Map<String, String> buildFeedbackBody({
  required FeedbackKind kind,
  required String message,
  required String contact,
  required String platform,
}) {
  final trimmedContact = contact.trim();
  return {
    'app': _appId,
    'kind': kind.wire,
    'message': message.trim(),
    if (trimmedContact.isNotEmpty) 'contact': trimmedContact,
    'platform': platform,
  };
}

/// Only 201 is a success; 429 has its own text; everything else failed.
FeedbackOutcome feedbackOutcomeForStatus(int status) => switch (status) {
  _httpCreated => FeedbackOutcome.sent,
  _httpTooManyRequests => FeedbackOutcome.rateLimited,
  _ => FeedbackOutcome.failed,
};

/// Sends a message to the developer's feedback inbox (no key in the app).
class FeedbackService {
  FeedbackService({
    http.Client? client,
    this.timeout = const Duration(seconds: 10),
  }) : _client = client ?? http.Client();

  static final _endpoint = Uri.parse(
    'https://feedback-inbox.avielnzmn.workers.dev/v1/feedback',
  );

  final http.Client _client;
  final Duration timeout;

  /// Network errors, timeouts and unparsable success replies are reported as
  /// [FeedbackOutcome.failed], never thrown.
  Future<FeedbackOutcome> send({
    required FeedbackKind kind,
    required String message,
    required String contact,
    required String platform,
  }) async {
    final body = buildFeedbackBody(
      kind: kind,
      message: message,
      contact: contact,
      platform: platform,
    );
    try {
      final response = await _client
          .post(
            _endpoint,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(timeout);
      final outcome = feedbackOutcomeForStatus(response.statusCode);
      if (outcome == FeedbackOutcome.sent && !_hasId(response.body)) {
        return FeedbackOutcome.failed;
      }
      return outcome;
    } on http.ClientException {
      return FeedbackOutcome.failed;
    } on IOException {
      // Includes HandshakeException and SocketException.
      return FeedbackOutcome.failed;
    } on TimeoutException {
      return FeedbackOutcome.failed;
    } on FormatException {
      // Response.body decodes the bytes, and jsonDecode parses them.
      return FeedbackOutcome.failed;
    }
  }

  bool _hasId(String responseBody) {
    final decoded = jsonDecode(responseBody);
    return decoded is Map<String, dynamic> && decoded['id'] is num;
  }

  void close() => _client.close();
}
