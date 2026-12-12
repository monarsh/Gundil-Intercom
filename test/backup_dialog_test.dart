import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:p2p_intercom/src/intercom_service.dart';
import 'package:p2p_intercom/ui/backup_dialog.dart';

IntercomService _service(String id, {List<SavedPeer> peers = const []}) =>
    IntercomService(
      selfId: id,
      name: id,
      audio: FakeAudioEngine(),
      enableDiscovery: false,
      savedPeers: peers,
    );

Widget _host(IntercomService service) => MaterialApp(
  home: Scaffold(
    body: Builder(
      builder: (context) => Column(
        children: [
          TextButton(
            onPressed: () => BackupDialogs.exportPeers(context, service),
            child: const Text('export peers'),
          ),
          TextButton(
            onPressed: () => BackupDialogs.import(context, service),
            child: const Text('import'),
          ),
        ],
      ),
    ),
  ),
);

void main() {
  final alicePeers = [
    SavedPeer(key: 'k1', host: '127.0.0.1', port: 1, label: 'Garage'),
  ];

  tearDown(() {
    BackupDialogs.debugSave = null;
    BackupDialogs.debugOpen = null;
  });

  testWidgets('peers export to a file; import loads it', (tester) async {
    final saved = <String, String>{};
    BackupDialogs.debugSave = (name, Uint8List bytes) async {
      saved[name] = utf8.decode(bytes);
      return Uri.file('/tmp/$name');
    };
    final alice = _service('alice', peers: alicePeers);
    await tester.pumpWidget(_host(alice));

    await tester.tap(find.text('export peers'));
    await tester.pumpAndSettle();
    expect(find.text('Export peers'), findsOneWidget);
    expect(find.textContaining('your 1 peer to a file'), findsOneWidget);
    await tester.tap(find.text('Save file'));
    await tester.pumpAndSettle();
    expect(find.text('Peers list exported'), findsOneWidget);
    final peerName = saved.keys.single;
    expect(
      peerName,
      matches(RegExp(r'^gundil-intercom-settings-\d{8}\.json$')),
    );
    final peerFile = saved[peerName]!;
    expect(peerFile, contains('Garage'));

    final bob = _service('bob');
    await tester.pumpWidget(_host(bob));
    await tester.pumpAndSettle();
    BackupDialogs.debugOpen = () async => peerFile;
    await tester.tap(find.text('import'));
    await tester.pumpAndSettle();
    expect(find.text('Import peers'), findsOneWidget);
    await tester.tap(find.text('Open file'));
    await tester.pumpAndSettle();
    expect(find.text('Added 1 peer.'), findsOneWidget);
    expect(bob.savedPeers.single.label, 'Garage');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await alice.shutdown();
    await bob.shutdown();
  });

  testWidgets('copy and paste work too, and a wrong text is refused', (
    tester,
  ) async {
    String? clip;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clip = (call.arguments as Map)['text'] as String?;
        } else if (call.method == 'Clipboard.getData') {
          return {'text': clip};
        }
        return null;
      },
    );
    final alice = _service('alice', peers: alicePeers);
    await tester.pumpWidget(_host(alice));
    await tester.tap(find.text('export peers'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Peers list copied'), findsOneWidget);
    expect(clip, contains('Garage'));

    final bob = _service('bob');
    await tester.pumpWidget(_host(bob));
    await tester.pumpAndSettle();
    final good = clip;
    clip = 'my shopping list';
    await tester.tap(find.text('import'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Paste'));
    await tester.pumpAndSettle();
    expect(
      find.text('This is not a Gundil Intercom peers list'),
      findsOneWidget,
    );
    expect(find.text('Import peers'), findsWidgets);

    clip = good;
    await tester.tap(find.text('Paste'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(bob.savedPeers.single.label, 'Garage');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await alice.shutdown();
    await bob.shutdown();
  });
}
