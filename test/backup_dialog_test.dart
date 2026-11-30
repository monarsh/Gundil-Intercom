import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:p2p_intercom/src/intercom_service.dart';
import 'package:p2p_intercom/ui/backup_dialog.dart';

IntercomService _service(
  String id, {
  List<SavedPeer> peers = const [],
  List<SavedCamera> cameras = const [],
}) => IntercomService(
  selfId: id,
  name: id,
  audio: FakeAudioEngine(),
  enableDiscovery: false,
  savedPeers: peers,
  cameras: cameras,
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
            onPressed: () => BackupDialogs.exportCameras(context, service),
            child: const Text('export cameras'),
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
  final aliceCameras = [
    SavedCamera(
      key: 'c1',
      name: 'Yard',
      kind: SavedCamera.kindRtsp,
      host: '127.0.0.1',
      rtspUser: 'admin',
      rtspPassword: 'yard-secret',
      rtspPort: 1,
      rtspPath: '/live',
    ),
  ];

  tearDown(() {
    BackupDialogs.debugSave = null;
    BackupDialogs.debugOpen = null;
  });

  testWidgets('peers and cameras export to separate files; import loads each', (
    tester,
  ) async {
    final saved = <String, String>{};
    BackupDialogs.debugSave = (name, Uint8List bytes) async {
      saved[name] = utf8.decode(bytes);
      return Uri.file('/tmp/$name');
    };
    final alice = _service('alice', peers: alicePeers, cameras: aliceCameras);
    await tester.pumpWidget(_host(alice));

    // Cameras, without the passwords.
    await tester.tap(find.text('export cameras'));
    await tester.pumpAndSettle();
    expect(find.text('Export cameras'), findsOneWidget);
    expect(find.textContaining('your 1 camera to a file'), findsOneWidget);
    await tester.tap(find.text('Include camera passwords'));
    await tester.pump();
    await tester.tap(find.text('Save file'));
    await tester.pumpAndSettle();
    expect(find.text('Cameras list exported'), findsOneWidget);
    final camName = saved.keys.single;
    expect(camName, matches(RegExp(r'^gundil-intercom-cameras-.*\.json$')));
    final camFile = saved[camName]!;
    expect(camFile, contains('Yard'));
    expect(camFile, isNot(contains('Garage')));
    expect(camFile, isNot(contains('yard-secret')));

    // Peers: no password question, no cameras in the file.
    await tester.tap(find.text('export peers'));
    await tester.pumpAndSettle();
    expect(find.text('Export peers'), findsOneWidget);
    expect(find.textContaining('your 1 peer to a file'), findsOneWidget);
    expect(find.text('Include camera passwords'), findsNothing);
    await tester.tap(find.text('Save file'));
    await tester.pumpAndSettle();
    expect(find.text('Peers list exported'), findsOneWidget);
    final peerName = saved.keys.firstWhere((n) => n != camName);
    expect(peerName, matches(RegExp(r'^gundil-intercom-peers-.*\.json$')));
    final peerFile = saved[peerName]!;
    expect(peerFile, contains('Garage'));
    expect(peerFile, isNot(contains('Yard')));

    final bob = _service('bob');
    await tester.pumpWidget(_host(bob));
    await tester.pumpAndSettle();
    BackupDialogs.debugOpen = () async => camFile;
    await tester.tap(find.text('import'));
    await tester.pumpAndSettle();
    expect(find.text('Import list'), findsOneWidget);
    await tester.tap(find.text('Open file'));
    await tester.pumpAndSettle();
    expect(
      find.text('Added 1 camera. 1 camera has no password: edit to add it.'),
      findsOneWidget,
    );
    expect(bob.cameras.single.rtspUser, 'admin');
    expect(bob.savedPeers, isEmpty);

    BackupDialogs.debugOpen = () async => peerFile;
    await tester.tap(find.text('import'));
    await tester.pumpAndSettle();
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
    final alice = _service('alice', peers: alicePeers, cameras: aliceCameras);
    await tester.pumpWidget(_host(alice));
    await tester.tap(find.text('export cameras'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Cameras list copied'), findsOneWidget);
    expect(clip, contains('yard-secret'));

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
      find.text('This is not a Gundil Intercom peers or cameras list'),
      findsOneWidget,
    );
    expect(find.text('Import list'), findsWidgets);

    clip = good;
    await tester.tap(find.text('Paste'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(bob.cameras.single.rtspPassword, 'yard-secret');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await alice.shutdown();
    await bob.shutdown();
  });
}
