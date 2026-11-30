import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../src/intercom_service.dart';

/// Saves the peers list or the cameras list as a backup file, and loads
/// either (or an older file with both), e.g. to move them to another phone
/// or computer.
class BackupDialogs {
  /// Test hooks: stand in for the system's save / open file windows.
  static Future<Uri?> Function(String name, Uint8List bytes)? debugSave;
  static Future<String?> Function()? debugOpen;

  static String _fileName(String what) {
    final d = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return 'gundil-intercom-$what-${d.year}-${two(d.month)}-${two(d.day)}.json';
  }

  static void _say(BuildContext context, String text) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text)));

  /// ⋮ More → Export peers.
  static Future<void> exportPeers(
    BuildContext context,
    IntercomService service,
  ) => _export(context, service, cameras: false);

  /// ⋮ More → Export cameras.
  static Future<void> exportCameras(
    BuildContext context,
    IntercomService service,
  ) => _export(context, service, cameras: true);

  static Future<void> _export(
    BuildContext context,
    IntercomService service, {
    required bool cameras,
  }) {
    final count = cameras ? service.cameras.length : service.savedPeers.length;
    final what = cameras ? 'cameras' : 'peers';
    final one = cameras ? 'camera' : 'peer';
    final camPasswords =
        cameras &&
        service.cameras.any(
          (c) => c.cloudPassword.isNotEmpty || c.rtspPassword.isNotEmpty,
        );
    var passwords = true;
    String text() => service.exportContacts(
      passwords: passwords,
      peers: !cameras,
      cameras: cameras,
    );
    return showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          Future<void> done(String message) async {
            Navigator.pop(ctx);
            _say(context, message);
          }

          Future<void> save() async {
            final bytes = Uint8List.fromList(utf8.encode(text()));
            try {
              final uri =
                  await (debugSave?.call(_fileName(what), bytes) ??
                      FilePicker.saveFile(
                        dialogTitle: 'Save the $what list',
                        fileName: _fileName(what),
                        bytes: bytes,
                        mimeType: 'application/json',
                      ));
              if (uri == null || !ctx.mounted) return;
              await done('${cameras ? 'Cameras' : 'Peers'} list exported');
            } catch (e) {
              if (!ctx.mounted) return;
              _say(
                context,
                'Could not open the save window ($e). Use Copy instead.',
              );
            }
          }

          Future<void> copy() async {
            await Clipboard.setData(ClipboardData(text: text()));
            if (!ctx.mounted) return;
            await done(
              '${cameras ? 'Cameras' : 'Peers'} list copied. Paste it into a '
              'note or message to keep it.',
            );
          }

          return AlertDialog(
            title: Text('Export $what'),
            content: SizedBox(
              width: 380,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Saves your $count $one${count == 1 ? '' : 's'} to a '
                    'file. Load it later with "Import list", on this device '
                    'or another phone or computer.',
                  ),
                  if (camPasswords) ...[
                    const SizedBox(height: 8),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Include camera passwords'),
                      subtitle: Text(
                        passwords
                            ? 'Anyone with the file can see your cameras: '
                                  'keep it private.'
                            : 'You will type the passwords again after '
                                  'importing.',
                      ),
                      value: passwords,
                      onChanged: (v) => setLocal(() => passwords = v ?? true),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              TextButton(onPressed: copy, child: const Text('Copy')),
              FilledButton.icon(
                onPressed: save,
                icon: const Icon(Icons.save_alt),
                label: const Text('Save file'),
              ),
            ],
          );
        },
      ),
    );
  }

  static Future<void> import(BuildContext context, IntercomService service) {
    return showDialog<void>(
      context: context,
      builder: (ctx) {
        void load(String? text) {
          if (text == null) return;
          try {
            final result = service.importContacts(text);
            Navigator.pop(ctx);
            _say(context, result.toString());
          } on FormatException catch (e) {
            _say(context, e.message);
          }
        }

        Future<void> open() async {
          try {
            String? text;
            if (debugOpen != null) {
              text = await debugOpen!();
            } else {
              final file = await FilePicker.pickFile(
                dialogTitle: 'Open a peers or cameras list',
              );
              if (file == null) return;
              final bytes = await file.readAsBytes();
              if (bytes.length > 1 << 20) {
                text = '';
              } else {
                text = utf8.decode(bytes, allowMalformed: true);
              }
            }
            if (!ctx.mounted) return;
            load(text);
          } catch (e) {
            if (!ctx.mounted) return;
            _say(
              context,
              'Could not open the file ($e). Copy its text and use Paste.',
            );
          }
        }

        Future<void> paste() async {
          final data = await Clipboard.getData(Clipboard.kTextPlain);
          if (!ctx.mounted) return;
          final text = data?.text ?? '';
          if (text.trim().isEmpty) {
            _say(context, 'Nothing to paste: copy the list first.');
            return;
          }
          load(text);
        }

        return AlertDialog(
          title: const Text('Import list'),
          content: const SizedBox(
            width: 380,
            child: Text(
              'Adds the peers or cameras from a file saved with "Export '
              'peers" or "Export cameras" (or an older list with both). '
              'Those already here are kept as they are; nothing is removed.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            TextButton(onPressed: paste, child: const Text('Paste')),
            FilledButton.icon(
              onPressed: open,
              icon: const Icon(Icons.folder_open),
              label: const Text('Open file'),
            ),
          ],
        );
      },
    );
  }
}
