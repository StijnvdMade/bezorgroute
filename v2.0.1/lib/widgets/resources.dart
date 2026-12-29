import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../language.dart';
import '../services/import_prompt.dart';

enum Resource {
  chat('https://chatgpt.com/'),
  releases('https://github.com/StijnvdMade/bezorgroute/releases'),
  linkedIn('https://www.linkedin.com/in/stijn-van-der-made');

  const Resource(this.url);
  final String url;

  Future<void> open(BuildContext context) async {
    try {
      if (await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } catch (_) {
      // The URL remains selectable even if the device has no browser.
    }
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(ctx.tr('Link niet geopend', 'Unable to open link')),
        content: SelectableText(url),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(ctx.tr('Sluiten', 'Close')),
          ),
        ],
      ),
    );
  }
}

Future<void> copyPrompt(BuildContext context) async {
  final lang = context.language;
  final messenger = ScaffoldMessenger.of(context);
  String message;
  try {
    await Clipboard.setData(
      ClipboardData(text: lang.text(ImportPrompt.dutch, ImportPrompt.english)),
    );
    message = lang.text(
      'Prompt gekopieerd. Plak hem bij je foto in ChatGPT.',
      'Prompt copied. Paste it with your photo in ChatGPT.',
    );
  } catch (_) {
    message = lang.text(
      'Kopiëren mislukt. Selecteer de tekst onder Bekijk prompt.',
      'Copy failed. Select the text under View prompt.',
    );
  }
  if (!context.mounted) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
