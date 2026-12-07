import 'dart:convert';

import 'package:intercom_core/intercom_core.dart';
import 'package:test/test.dart';

void main() {
  final nodes = <IntercomCore>[];
  Future<IntercomCore> node(String id, String name) async {
    final c = IntercomCore(
      selfId: id,
      name: name,
      audio: FakeAudioEngine(),
      preferredPort: 0,
      enableDiscovery: false,
      rogerBeep: false,
      echoSuppression: false,
    );
    nodes.add(c);
    await c.start();
    return c;
  }

  tearDown(() async {
    await Future.wait([for (final n in nodes) n.shutdown()]);
    nodes.clear();
  });

  test('a peers list exported on one device is added on another', () async {
    final alice = await node('alice-id', 'Alice');
    final bob = await node('bob-id', 'Bob');
    expect(
      await alice.addSavedPeer(host: '127.0.0.1', port: bob.listenPort!),
      isTrue,
    );
    await alice.addSavedPeer(
      host: '127.0.0.2',
      port: 1,
      label: 'Garage',
      altHost: '100.64.0.9',
    );
    final file = alice.exportContacts();
    final json = jsonDecode(file) as Map;
    expect(json['format'], contactsFormat);
    expect(json.containsKey('cameras'), isFalse);

    final carol = await node('carol-id', 'Carol');
    final result = carol.importContacts(file);
    expect(result.peersAdded, 2);
    expect(result.skipped, 0);
    expect(
      carol.savedPeers.map((s) => s.label),
      containsAll(<String>['Garage']),
    );
    expect(
      carol.savedPeers.firstWhere((s) => s.label == 'Garage').altHost,
      '100.64.0.9',
    );

    // Loading it again adds nothing.
    final again = carol.importContacts(file);
    expect(again.peersAdded, 0);
    expect(again.skipped, 2);
    expect(again.toString(), contains('already in the list'));
  });

  test('a device skips itself in the list', () async {
    final alice = await node('alice-id', 'Alice');
    final bob = await node('bob-id', 'Bob');
    await alice.addSavedPeer(host: '127.0.0.1', port: bob.listenPort!);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    final result = bob.importContacts(alice.exportContacts());
    expect(result.skipped, greaterThanOrEqualTo(1));
  });

  test('another file is refused', () async {
    final alice = await node('alice-id', 'Alice');
    expect(() => alice.importContacts('{"a": 1}'), throwsFormatException);
    expect(() => alice.importContacts('not json'), throwsFormatException);
  });
}
