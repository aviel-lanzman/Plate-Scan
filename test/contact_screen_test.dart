import 'dart:async';
import 'dart:convert';
import 'dart:io' show HandshakeException;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:plate_scan/screens/about_screen.dart';
import 'package:plate_scan/screens/contact_screen.dart';
import 'package:plate_scan/services/report_service.dart';

const _sent = 'ההודעה נשלחה. תודה!';
const _failed = 'ההודעה לא נשלחה. הטקסט נשמר כאן, אפשר לנסות שוב.';
const _limited = 'נשלחו הרבה הודעות בזמן קצר. אפשר לנסות שוב בעוד כמה דקות.';
const _empty = 'צריך לכתוב הודעה לפני השליחה.';

class _CloseCounter extends MockClient {
  _CloseCounter() : super((_) async => http.Response('{}', 502));

  int closed = 0;

  @override
  void close() => closed++;
}

Future<void> _pump(WidgetTester tester, http.Client client) =>
    tester.pumpWidget(
      MaterialApp(
        home: ContactScreen(client: client, platform: 'android'),
      ),
    );

Finder get _messageField => find.widgetWithText(TextField, 'ההודעה');
Finder get _contactField =>
    find.widgetWithText(TextField, 'איך לחזור אליך (לא חובה)');

String _text(Finder field) =>
    (field.evaluate().single.widget as TextField).controller!.text;

void main() {
  testWidgets('201 shows success and clears the fields; body is exact', (
    tester,
  ) async {
    final bodies = <Object?>[];
    await _pump(
      tester,
      MockClient((request) async {
        bodies.add(jsonDecode(request.body));
        return http.Response('{"id": 1}', 201);
      }),
    );
    await tester.tap(find.text('תקלה'));
    await tester.enterText(_messageField, '  נתקע  ');
    await tester.enterText(_contactField, 'a@b.co');
    await tester.tap(find.text('שליחה'));
    await tester.pumpAndSettle();
    expect(find.text(_sent), findsOneWidget);
    expect(_text(_messageField), '');
    expect(_text(_contactField), '');
    expect(bodies, [
      {
        'app': 'plate-scan',
        'kind': 'bug',
        'message': 'נתקע',
        'contact': 'a@b.co',
        'platform': 'android',
      },
    ]);
  });

  testWidgets('default kind is suggestion and empty contact is omitted', (
    tester,
  ) async {
    final bodies = <Map<String, dynamic>>[];
    await _pump(
      tester,
      MockClient((request) async {
        bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
        return http.Response('{"id": 1}', 201);
      }),
    );
    await tester.enterText(_messageField, 'רעיון');
    await tester.tap(find.text('שליחה'));
    await tester.pumpAndSettle();
    expect(bodies.single['kind'], 'suggestion');
    expect(bodies.single.containsKey('contact'), isFalse);
  });

  testWidgets('502 shows failure and keeps the typed text', (tester) async {
    var requests = 0;
    await _pump(
      tester,
      MockClient((_) async {
        requests++;
        return http.Response('{}', 502);
      }),
    );
    await tester.enterText(_messageField, 'שלום');
    await tester.enterText(_contactField, '050');
    await tester.tap(find.text('שליחה'));
    await tester.pumpAndSettle();
    expect(find.text(_failed), findsOneWidget);
    expect(_text(_messageField), 'שלום');
    expect(_text(_contactField), '050');
    await tester.tap(find.text('שליחה'));
    await tester.pumpAndSettle();
    expect(requests, 2);
  });

  testWidgets('network error shows failure and keeps the typed text', (
    tester,
  ) async {
    await _pump(
      tester,
      MockClient((_) async => throw http.ClientException('down')),
    );
    await tester.enterText(_messageField, 'שלום');
    await tester.tap(find.text('שליחה'));
    await tester.pumpAndSettle();
    expect(find.text(_failed), findsOneWidget);
    expect(_text(_messageField), 'שלום');
  });

  testWidgets('IO error and a non-UTF-8 201 body fail, send stays usable', (
    tester,
  ) async {
    var requests = 0;
    await _pump(
      tester,
      MockClient((_) async {
        requests++;
        if (requests == 1) throw const HandshakeException('tls');
        return http.Response.bytes([0xff, 0xfe, 0xfd], 201);
      }),
    );
    await tester.enterText(_messageField, 'שלום');
    await tester.tap(find.text('שליחה'));
    await tester.pumpAndSettle();
    expect(find.text(_failed), findsOneWidget);
    await tester.tap(find.text('שליחה'));
    await tester.pumpAndSettle();
    expect(requests, 2);
    expect(find.text(_failed), findsOneWidget);
    expect(find.text('שליחה'), findsOneWidget);
    expect(_text(_messageField), 'שלום');
  });

  testWidgets('input caps: message 4000, contact 200', (tester) async {
    await _pump(tester, MockClient((_) async => http.Response('{}', 502)));
    await tester.enterText(_messageField, 'a' * 4001);
    await tester.enterText(_contactField, 'b' * 201);
    expect(_text(_messageField).length, 4000);
    expect(_text(_contactField).length, 200);
  });

  testWidgets('429 shows the rate limit text and keeps the text', (
    tester,
  ) async {
    await _pump(tester, MockClient((_) async => http.Response('{}', 429)));
    await tester.enterText(_messageField, 'שלום');
    await tester.tap(find.text('שליחה'));
    await tester.pumpAndSettle();
    expect(find.text(_limited), findsOneWidget);
    expect(_text(_messageField), 'שלום');
  });

  testWidgets('empty or blank message sends nothing', (tester) async {
    var requests = 0;
    await _pump(
      tester,
      MockClient((_) async {
        requests++;
        return http.Response('{"id": 1}', 201);
      }),
    );
    await tester.tap(find.text('שליחה'));
    await tester.pump();
    expect(find.text(_empty), findsOneWidget);
    await tester.enterText(_messageField, '   \n ');
    await tester.tap(find.text('שליחה'));
    await tester.pump();
    expect(find.text(_empty), findsOneWidget);
    expect(requests, 0);
  });

  testWidgets('double tap while in flight sends one request', (tester) async {
    var requests = 0;
    final reply = Completer<http.Response>();
    await _pump(
      tester,
      MockClient((_) {
        requests++;
        return reply.future;
      }),
    );
    await tester.enterText(_messageField, 'שלום');
    await tester.tap(find.text('שליחה'));
    await tester.tap(find.text('שליחה'));
    await tester.pump();
    expect(find.text('בשליחה...'), findsOneWidget);
    await tester.tap(find.text('בשליחה...'));
    reply.complete(http.Response('{"id": 1}', 201));
    await tester.pumpAndSettle();
    expect(requests, 1);
    expect(find.text(_sent), findsOneWidget);
  });

  testWidgets('the screen closes the client when it is removed', (
    tester,
  ) async {
    final client = _CloseCounter();
    await _pump(tester, client);
    await tester.pumpWidget(const SizedBox());
    expect(client.closed, 1);
  });

  testWidgets('cancel closes the form without sending', (tester) async {
    var requests = 0;
    final client = MockClient((_) async {
      requests++;
      return http.Response('{"id": 1}', 201);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => ContactScreen(client: client),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(_messageField, 'שלום');
    await tester.tap(find.text('ביטול'));
    await tester.pumpAndSettle();
    expect(find.byType(ContactScreen), findsNothing);
    expect(requests, 0);
  });

  testWidgets('About shows the contact entry and it opens the form', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AboutScreen(report: ReportService(), onShowGuidelines: () {}),
      ),
    );
    await tester.tap(find.text('צור קשר'));
    await tester.pumpAndSettle();
    expect(find.byType(ContactScreen), findsOneWidget);
    expect(find.text('שליחה'), findsOneWidget);
  });
}
