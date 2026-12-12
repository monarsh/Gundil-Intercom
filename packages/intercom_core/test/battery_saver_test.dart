import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:intercom_core/intercom_core.dart';
import 'package:test/test.dart';

class _Hooks extends PlatformHooks {
  _Hooks(this.kind, {this.low = false, this.power = PowerSource.unknown});
  final NetworkKind kind;
  final bool low;
  final PowerSource power;
  @override
  Future<NetworkKind> networkKind() async => kind;
  @override
  Future<bool> lowPowerMode() async => low;
  @override
  Future<PowerSource> powerSource() async => power;
}

class _BusyHooks extends PlatformHooks {
  _BusyHooks(this.calls);
  final List<bool> calls;
  @override
  Future<void> setBusy(bool busy) async => calls.add(busy);
}

IntercomCore _node(
  String id,
  NetworkKind kind, {
  bool low = false,
  PowerSource power = PowerSource.unknown,
}) => IntercomCore(
  selfId: id,
  name: id,
  audio: FakeAudioEngine(),
  preferredPort: 0,
  enableDiscovery: false,
  rogerBeep: false,
  echoSuppression: false,
  hooks: _Hooks(kind, low: low, power: power),
);

/// Forwards a TCP connection and counts what goes through.
class _Counter {
  _Counter._(this._server, int target) {
    _server.listen((client) async {
      final up = await Socket.connect(InternetAddress.loopbackIPv4, target);
      _sockets.addAll([client, up]);
      client.listen(
        (d) {
          chunks++;
          up.add(d);
        },
        onDone: up.destroy,
        onError: (_) => up.destroy(),
      );
      up.listen(
        (d) {
          chunks++;
          client.add(d);
        },
        onDone: client.destroy,
        onError: (_) => client.destroy(),
      );
    });
  }
  static Future<_Counter> start(int target) async => _Counter._(
    await ServerSocket.bind(InternetAddress.loopbackIPv4, 0),
    target,
  );
  final ServerSocket _server;
  final List<Socket> _sockets = [];
  int chunks = 0;
  int get port => _server.port;
  Future<void> close() async {
    await _server.close();
    for (final s in _sockets) {
      s.destroy();
    }
  }
}

Future<void> _eventually(bool Function() ok) async {
  final end = DateTime.now().add(const Duration(seconds: 5));
  while (!ok()) {
    if (DateTime.now().isAfter(end)) fail('not met in time');
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

/// How many pieces go over an idle link in 8 s between a phone on [kind]
/// and a PC (no saving).
Future<int> _idleTraffic(NetworkKind kind) async {
  final phone = _node('phone', kind), pc = _node('pc', NetworkKind.unknown);
  await Future.wait([phone.start(), pc.start()]);
  final relay = await _Counter.start(pc.listenPort!);
  addTearDown(() async {
    await relay.close();
    await Future.wait([phone.shutdown(), pc.shutdown()]);
  });
  expect(phone.networkKind, kind);
  expect(await phone.addSavedPeer(host: '127.0.0.1', port: relay.port), true);
  await _eventually(() => pc.peer('phone')?.connected ?? false);
  await Future<void>.delayed(const Duration(milliseconds: 500));
  relay.chunks = 0;
  await Future<void>.delayed(const Duration(seconds: 8));
  // Still linked either way.
  expect(pc.peer('phone')!.connected, isTrue);
  expect(phone.peer('pc')!.connected, isTrue);
  return relay.chunks;
}

void main() {
  test('idle intervals by network', () {
    expect(IntercomCore.idlePing(NetworkKind.unknown).inSeconds, 5);
    expect(IntercomCore.idlePing(NetworkKind.wifi).inSeconds, 15);
    expect(IntercomCore.idlePing(NetworkKind.mobile).inSeconds, 30);
    expect(IntercomCore.idleAnnounce(NetworkKind.mobile), isNull);
    expect(IntercomCore.idleAnnounce(NetworkKind.wifi)!.inSeconds, 10);
    expect(
      IntercomCore.idleRetry(
        NetworkKind.mobile,
        const Duration(seconds: 5),
      ).inSeconds,
      60,
    );
  });

  test('without saving, an idle link is pinged every 5 s', () async {
    expect(await _idleTraffic(NetworkKind.unknown), greaterThan(0));
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('on mobile data, the PC pings the idle phone rarely too', () async {
    expect(await _idleTraffic(NetworkKind.mobile), 0);
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('on Wi-Fi, also quiet for more than 5 s', () async {
    expect(await _idleTraffic(NetworkKind.wifi), 0);
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('low power mode uses the mobile pace, also on Wi-Fi', () async {
    DebugLog.instance.clear();
    final phone = _node('phone', NetworkKind.wifi, low: true);
    await phone.start();
    addTearDown(phone.shutdown);
    expect(phone.networkKind, NetworkKind.wifi);
    expect(phone.lowPower, isTrue);
    String last() => DebugLog.instance.entries
        .map((e) => e.toString())
        .lastWhere((l) => l.contains('Battery:'), orElse: () => '');
    expect(last(), contains('battery saver on'));
    expect(last(), contains('keep-alive every 30 s'));
    phone.setLowPower(false);
    expect(phone.lowPower, isFalse);
    expect(last(), contains('keep-alive every 15 s'));
    // A desktop PC saves nothing, until its battery saver is on.
    final pc = _node('pc', NetworkKind.unknown);
    await pc.start();
    addTearDown(pc.shutdown);
    expect(pc.savingBattery, isFalse);
    pc.setLowPower(true);
    expect(pc.savingBattery, isTrue);
    expect(last(), contains('keep-alive every 30 s'));
  });

  test('battery or mains sets the saving', () async {
    final laptop = _node('laptop', NetworkKind.unknown);
    await laptop.start();
    addTearDown(laptop.shutdown);
    expect(laptop.savingBattery, isFalse);
    // A laptop on battery saves as on Wi-Fi.
    laptop.setPowerSource(PowerSource.battery);
    expect(laptop.savingBattery, isTrue);
    expect(laptop.batterySavingSummary, contains('on battery'));
    expect(laptop.batterySavingSummary, contains('every 15 s'));
    // A phone on mobile data that is charging saves nothing.
    final phone = _node('phone2', NetworkKind.mobile);
    await phone.start();
    addTearDown(phone.shutdown);
    expect(phone.savingBattery, isTrue);
    phone.setPowerSource(PowerSource.mains);
    expect(phone.savingBattery, isFalse);
    expect(phone.batterySavingSummary, contains('no battery saving'));
    // The battery saver wins over mains.
    phone.setLowPower(true);
    expect(phone.savingBattery, isTrue);
  });

  test('the power state is read at start from the hooks', () async {
    final n = _node('n', NetworkKind.wifi, power: PowerSource.mains);
    await n.start();
    addTearDown(n.shutdown);
    expect(n.powerSource, PowerSource.mains);
    expect(n.savingBattery, isFalse);
  });

  test('busy keeps the device awake only during a call', () async {
    final busyCalls = <bool>[];
    IntercomCore node(String id) => IntercomCore(
      selfId: id,
      name: id,
      audio: FakeAudioEngine(),
      preferredPort: 0,
      enableDiscovery: false,
      echoSuppression: false,
      hooks: _BusyHooks(id == 'alice' ? busyCalls : <bool>[]),
    );
    final alice = node('alice'), bob = node('bob');
    await Future.wait([alice.start(), bob.start()]);
    addTearDown(() => Future.wait([alice.shutdown(), bob.shutdown()]));
    expect(alice.busy, isFalse);
    await alice.addSavedPeer(host: '127.0.0.1', port: bob.listenPort!);
    alice.selectTarget(const PeerTarget('bob'));
    await alice.connect();
    await _eventually(() => alice.conversation?.isConnected ?? false);
    await _eventually(() => alice.busy);
    expect(busyCalls, contains(true));
    alice.hangUp();
    await _eventually(() => !alice.busy);
    expect(busyCalls.last, isFalse);
  });

  test('idle network checks are less often while saving', () {
    expect(IntercomCore.idleNetworkCheck(NetworkKind.unknown).inSeconds, 2);
    expect(IntercomCore.idleNetworkCheck(NetworkKind.wifi).inSeconds, 6);
    expect(IntercomCore.idleNetworkCheck(NetworkKind.mobile).inSeconds, 10);
  });

  group('Linux power state', () {
    late Directory root;
    setUp(() => root = Directory.systemTemp.createTempSync('power'));
    tearDown(() => root.deleteSync(recursive: true));

    void supply(String name, Map<String, String> files) {
      final d = Directory('${root.path}/supply/$name')
        ..createSync(recursive: true);
      files.forEach((k, v) => File('${d.path}/$k').writeAsStringSync('$v\n'));
    }

    DesktopPower read() => linuxPower(
      supplies: '${root.path}/supply',
      profile: '${root.path}/profile',
    );

    test('no system battery: mains', () {
      supply('hidpp_battery_0', {
        'type': 'Battery',
        'scope': 'Device',
        'status': 'Discharging',
      });
      expect(read().source, PowerSource.mains);
    });

    test('laptop unplugged: battery', () {
      supply('AC', {'type': 'Mains', 'online': '0'});
      supply('BAT0', {'type': 'Battery', 'status': 'Discharging'});
      expect(read().source, PowerSource.battery);
    });

    test('laptop plugged in: mains', () {
      supply('AC', {'type': 'Mains', 'online': '1'});
      supply('BAT0', {'type': 'Battery', 'status': 'Charging'});
      expect(read().source, PowerSource.mains);
    });

    test('power saver profile', () {
      File('${root.path}/profile').writeAsStringSync('low-power\n');
      expect(read().lowPower, isTrue);
      File('${root.path}/profile').writeAsStringSync('balanced\n');
      expect(read().lowPower, isFalse);
    });
  });

  test('a slower announcer stays online between its beacons', () {
    final b = Discovery.parseBeacon(
      utf8.encode(
        jsonEncode({
          'app': 'p2p-intercom',
          'id': 'phone',
          'port': 47801,
          'every': 10,
        }),
      ),
      InternetAddress.loopbackIPv4,
      'me',
    )!;
    expect(b.every, const Duration(seconds: 10));
    final p = Peer(
      id: 'phone',
      name: 'Phone',
      platform: 'android',
      address: InternetAddress.loopbackIPv4,
      port: 47801,
    )..lastBeacon = DateTime.now().subtract(const Duration(seconds: 12));
    expect(p.online, isFalse); // The usual 7 s.
    p.beaconEvery = b.every;
    expect(p.online, isTrue); // Up to 23 s.
  });
}
