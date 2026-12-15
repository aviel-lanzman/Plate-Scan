import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../services/feedback_service.dart';

const _kindLabels = {
  FeedbackKind.suggestion: 'הצעה',
  FeedbackKind.bug: 'תקלה',
  FeedbackKind.question: 'שאלה',
  FeedbackKind.other: 'אחר',
};

const _emptyMessageText = 'צריך לכתוב הודעה לפני השליחה.';
const _sentText = 'ההודעה נשלחה. תודה!';
const _failedText = 'ההודעה לא נשלחה. הטקסט נשמר כאן, אפשר לנסות שוב.';
const _rateLimitedText =
    'נשלחו הרבה הודעות בזמן קצר. אפשר לנסות שוב בעוד כמה דקות.';

/// Message form that goes straight to the developer.
class ContactScreen extends StatefulWidget {
  const ContactScreen({super.key, this.client, this.platform});

  /// HTTP client for the request (tests inject one); the screen owns the
  /// service built on it and closes it.
  final http.Client? client;

  /// Device type sent with the message; the running platform when null.
  final String? platform;

  @override
  State<ContactScreen> createState() => _ContactScreenState();
}

class _ContactScreenState extends State<ContactScreen> {
  late final FeedbackService _service = FeedbackService(client: widget.client);
  final _message = TextEditingController();
  final _contact = TextEditingController();
  FeedbackKind _kind = FeedbackKind.suggestion;
  bool _sending = false;
  String? _status;
  bool _statusIsError = false;

  @override
  void dispose() {
    _message.dispose();
    _contact.dispose();
    _service.close();
    super.dispose();
  }

  void _show(String text, {required bool error}) => setState(() {
    _status = text;
    _statusIsError = error;
  });

  Future<void> _send() async {
    if (_sending) return;
    if (_message.text.trim().isEmpty) {
      _show(_emptyMessageText, error: true);
      return;
    }
    setState(() {
      _sending = true;
      _status = null;
    });
    final outcome = await _service.send(
      kind: _kind,
      message: _message.text,
      contact: _contact.text,
      platform: widget.platform ?? Platform.operatingSystem,
    );
    if (!mounted) return;
    setState(() => _sending = false);
    switch (outcome) {
      case FeedbackOutcome.sent:
        _message.clear();
        _contact.clear();
        _show(_sentText, error: false);
      case FeedbackOutcome.rateLimited:
        _show(_rateLimitedText, error: true);
      case FeedbackOutcome.failed:
        _show(_failedText, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('צור קשר')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'ההודעה נשלחת ישירות למפתח. אפשר לכתוב הצעה, לדווח על תקלה או לשאול שאלה.',
          ),
          const SizedBox(height: 16),
          Text('סוג הפנייה', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final entry in _kindLabels.entries)
                ChoiceChip(
                  label: Text(entry.value),
                  selected: _kind == entry.key,
                  onSelected: (_) => setState(() => _kind = entry.key),
                ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _message,
            minLines: 4,
            maxLines: 8,
            inputFormatters: [
              LengthLimitingTextInputFormatter(feedbackMessageMaxLength),
            ],
            decoration: const InputDecoration(
              labelText: 'ההודעה',
              hintText: 'כתבו כאן את ההודעה',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _contact,
            inputFormatters: [
              LengthLimitingTextInputFormatter(feedbackContactMaxLength),
            ],
            decoration: const InputDecoration(
              labelText: 'איך לחזור אליך (לא חובה)',
              helperText: 'אימייל או טלפון, רק אם רוצים תשובה.',
              border: OutlineInputBorder(),
            ),
          ),
          if (_status != null) ...[
            const SizedBox(height: 16),
            Text(
              _status!,
              style: TextStyle(
                color: _statusIsError ? theme.colorScheme.error : null,
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              FilledButton(
                onPressed: _sending ? null : _send,
                child: Text(_sending ? 'בשליחה...' : 'שליחה'),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('ביטול'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
