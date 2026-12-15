import 'dart:async';
import 'dart:convert';
import 'dart:io' show SocketException;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:plate_scan/services/feedback_service.dart';

void main() {
  group('buildFeedbackBody', () {
    test('with contact', () {
      expect(
        buildFeedbackBody(
          kind: FeedbackKind.bug,
          message: 'נתקע',
          contact: 'a@b.co',
          platform: 'android',
        ),
        {
          'app': 'plate-scan',
          'kind': 'bug',
          'message': 'נתקע',
          'contact': 'a@b.co',
          'platform': 'android',
        },
      );
    });

    test('without contact the field is absent', () {
      final body = buildFeedbackBody(
        kind: FeedbackKind.suggestion,
        message: 'רעיון',
        contact: '  ',
        platform: 'ios',
      );
      expect(body, {
        'app': 'plate-scan',
        'kind': 'suggestion',
        'message': 'רעיון',
        'platform': 'ios',
      });
      expect(body.containsKey('contact'), isFalse);
    });

    test('message and contact are trimmed', () {
      final body = buildFeedbackBody(
        kind: FeedbackKind.question,
        message: '  שלום \n',
        contact: ' 050 ',
        platform: 'android',
      );
      expect(body['message'], 'שלום');
      expect(body['contact'], '050');
    });
  });

  test('only 201 is sent, 429 is rate limited, the rest failed', () {
    expect(feedbackOutcomeForStatus(201), FeedbackOutcome.sent);
    expect(feedbackOutcomeForStatus(200), FeedbackOutcome.failed);
    expect(feedbackOutcomeForStatus(429), FeedbackOutcome.rateLimited);
    expect(feedbackOutcomeForStatus(502), FeedbackOutcome.failed);
    expect(feedbackOutcomeForStatus(400), FeedbackOutcome.failed);
  });

  group('FeedbackService.send', () {
    Future<FeedbackOutcome> run(MockClient client, {Duration? timeout}) =>
        FeedbackService(
          client: client,
          timeout: timeout ?? const Duration(seconds: 10),
        ).send(
          kind: FeedbackKind.other,
          message: 'x',
          contact: '',
          platform: 'android',
        );

    test('posts the JSON body to the inbox', () async {
      late http.Request seen;
      final outcome = await run(
        MockClient((request) async {
          seen = request;
          return http.Response('{"id": 7}', 201);
        }),
      );
      expect(outcome, FeedbackOutcome.sent);
      expect(seen.method, 'POST');
      expect(
        seen.url.toString(),
        'https://feedback-inbox.avielnzmn.workers.dev/v1/feedback',
      );
      expect(seen.headers['Content-Type'], startsWith('application/json'));
      expect(jsonDecode(seen.body), {
        'app': 'plate-scan',
        'kind': 'other',
        'message': 'x',
        'platform': 'android',
      });
    });

    test('201 with an unparsable body failed', () async {
      expect(
        await run(MockClient((_) async => http.Response('oops', 201))),
        FeedbackOutcome.failed,
      );
    });

    test('network error failed', () async {
      expect(
        await run(MockClient((_) async => throw http.ClientException('down'))),
        FeedbackOutcome.failed,
      );
    });

    test('thrown IO error failed', () async {
      expect(
        await run(MockClient((_) async => throw const SocketException('x'))),
        FeedbackOutcome.failed,
      );
    });

    test('201 with a non-UTF-8 body failed', () async {
      expect(
        await run(
          MockClient((_) async => http.Response.bytes([0xff, 0xfe], 201)),
        ),
        FeedbackOutcome.failed,
      );
    });

    test('timeout failed', () async {
      final never = Completer<http.Response>();
      expect(
        await run(
          MockClient((_) => never.future),
          timeout: const Duration(milliseconds: 10),
        ),
        FeedbackOutcome.failed,
      );
    });
  });
}
