import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../network/api_client.dart';

/// Phone share sheet (WhatsApp, Email, Teams...) for photos, job sheets and
/// pins (MOM 06/11 point 2).

/// Downloads [url] with the signed-in session and opens the share sheet
/// with it as a file. Shows a SnackBar if the download fails.
Future<void> shareRemoteFile(
  BuildContext context, {
  required String url,
  required String fileName,
  required String mimeType,
  String? text,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final box = context.findRenderObject() as RenderBox?;
  messenger.showSnackBar(
    const SnackBar(
      content: Text('Preparing to share...'),
      duration: Duration(seconds: 2),
    ),
  );
  try {
    final response = await ApiClient.get(url);
    final isFile =
        response.statusCode == 200 &&
        response.bodyBytes.isNotEmpty &&
        !(response.headers['content-type'] ?? '').contains('json');
    if (!isFile) {
      messenger.showSnackBar(
        const SnackBar(content: Text('This file could not be prepared for sharing.')),
      );
      return;
    }
    final dir = await getTemporaryDirectory();
    final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final file = File('${dir.path}/$safeName');
    await file.writeAsBytes(response.bodyBytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: mimeType, name: safeName)],
        text: text,
        sharePositionOrigin: box == null
            ? null
            : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text('Unable to share: ${ApiClient.friendlyErrorMessage(e)}')),
    );
  }
}

/// Opens the share sheet with plain text (e.g. a pin summary).
Future<void> shareText(BuildContext context, String text, {String? subject}) async {
  final box = context.findRenderObject() as RenderBox?;
  await SharePlus.instance.share(
    ShareParams(
      text: text,
      subject: subject,
      sharePositionOrigin: box == null
          ? null
          : box.localToGlobal(Offset.zero) & box.size,
    ),
  );
}

/// File name from the last path segment of a URL (fallback [fallback]).
String fileNameFromUrl(String url, {String fallback = 'photo.jpg'}) {
  final segments = Uri.tryParse(url)?.pathSegments ?? const <String>[];
  final last = segments.isNotEmpty ? segments.last : '';
  return last.isNotEmpty ? last : fallback;
}
