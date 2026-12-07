/// Self-update on a schedule: checks GitHub a minute after start and every
/// 6 hours, downloads what is newer, and installs it the way the platform
/// allows ([UpdateInstaller]).
library;

import 'dart:async';
import 'dart:ffi' show Abi;
import 'dart:io';

import '../debug_log.dart';
import 'github_update.dart';

/// How one platform installs a downloaded file.
abstract class UpdateInstaller {
  /// False where the app can't install anything itself: the offer is only
  /// shown.
  bool get canInstall;

  /// What to tell people instead, when [canInstall] is false.
  String get manualHint => 'Install the new version by hand.';

  /// Installs [file] (checked already). May end this process (restart).
  Future<void> install(File file, UpdateOffer offer);
}

enum UpdateState {
  idle,
  checking,
  upToDate,
  available,
  downloading,
  ready,
  installing,
  failed,
}

class UpdateManager {
  UpdateManager({
    required this.enabled,
    required this.autoInstall,
    required this.identity,
    required this.installer,
    required this.downloadDir,
    this.isIdle,
    GitHubUpdateClient Function(UpdateIdentity id)? client,
  }) : _makeClient = client ?? ((id) => GitHubUpdateClient(identity: id));

  /// Checks run at all (More → Updates).
  bool enabled;

  /// Download and install without asking (when no call is on).
  bool autoInstall;

  final UpdateIdentity Function() identity;
  final UpdateInstaller installer;
  final Directory downloadDir;

  /// No call right now ([autoInstall] waits for this).
  final bool Function()? isIdle;
  final GitHubUpdateClient Function(UpdateIdentity id) _makeClient;

  static Duration firstCheck = const Duration(minutes: 1);
  static Duration checkEvery = const Duration(hours: 6);

  UpdateState state = UpdateState.idle;
  UpdateOffer? offer;
  String? error;
  DateTime? lastCheck;
  int received = 0, total = 0;
  File? _file;

  final StreamController<void> _changes = StreamController<void>.broadcast();

  /// Something above changed.
  Stream<void> get changes => _changes.stream;

  Timer? _timer;
  bool _busy = false;
  bool _stopped = false;

  void _set(UpdateState s, {String? err}) {
    state = s;
    error = err;
    if (!_changes.isClosed) _changes.add(null);
  }

  void _log(String m) => debugLog('update', m);

  void start() {
    _timer?.cancel();
    _timer = Timer(firstCheck, () {
      if (enabled) unawaited(check());
      _timer = Timer.periodic(checkEvery, (_) {
        if (enabled) unawaited(check());
      });
    });
  }

  void stop() {
    _stopped = true;
    _timer?.cancel();
    _changes.close();
  }

  /// Whether [offer] can be installed here (not only shown).
  bool get installable => offer != null && installer.canInstall;

  /// Asks GitHub; with [autoInstall] downloads and installs (when no call
  /// is on).
  Future<void> check() async {
    if (_busy || _stopped) return;
    _busy = true;
    _set(UpdateState.checking);
    try {
      final o = await _makeClient(identity()).check();
      lastCheck = DateTime.now();
      offer = o;
      if (o == null) {
        _set(UpdateState.upToDate);
        return;
      }
      _log('update to ${o.version} available');
      _set(UpdateState.available);
      if (autoInstall && installable) {
        _busy = false;
        await download();
        if (state == UpdateState.ready) await _installWhenIdle();
      }
    } catch (e) {
      _log('check failed: $e');
      lastCheck = DateTime.now();
      _set(UpdateState.failed, err: e.toString());
    } finally {
      _busy = false;
    }
  }

  /// Downloads the offered file.
  Future<void> download() async {
    final o = offer;
    if (_busy || o == null) return;
    _busy = true;
    received = 0;
    total = o.size;
    _set(UpdateState.downloading);
    try {
      _file = await _makeClient(identity()).download(
        o,
        downloadDir,
        onProgress: (n, t) {
          received = n;
          total = t;
          if (!_changes.isClosed) _changes.add(null);
        },
      );
      _log('downloaded ${o.file}');
      _set(UpdateState.ready);
    } catch (e) {
      _log('download failed: $e');
      _set(UpdateState.failed, err: e.toString());
    } finally {
      _busy = false;
    }
  }

  /// Downloads (if needed) and installs the offer now.
  Future<void> installNow() async {
    if (!installable) return;
    if (state != UpdateState.ready || _file == null) await download();
    final f = _file, o = offer;
    if (state != UpdateState.ready || f == null || o == null) return;
    _set(UpdateState.installing);
    try {
      _log('installing ${o.version}');
      await installer.install(f, o);
      // Still running: the installer handed over to the system (Android's
      // prompt).
      _set(UpdateState.ready);
    } catch (e) {
      _log('install failed: $e');
      _set(UpdateState.failed, err: e.toString());
    }
  }

  Future<void> _installWhenIdle() async {
    while (!_stopped && !(isIdle?.call() ?? true)) {
      await Future<void>.delayed(const Duration(seconds: 30));
    }
    if (!_stopped) await installNow();
  }
}

/// The CPU, as release files name it: "x86_64", "aarch64", "arm"…
String cpuName() => switch (Abi.current()) {
  Abi.linuxX64 || Abi.windowsX64 || Abi.macosX64 => 'x86_64',
  Abi.linuxArm64 || Abi.windowsArm64 || Abi.macosArm64 => 'aarch64',
  Abi.linuxArm => 'arm',
  _ => 'unknown',
};

/// A short OS description for the debug log.
String osDescription() =>
    '${Platform.operatingSystem} ${Platform.operatingSystemVersion}'.trim();
