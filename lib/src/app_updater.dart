import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'intercom_service.dart';
import 'settings.dart';

/// Self-update in the app: what this installed copy is, and how this
/// platform installs a new version from GitHub (see UpdateManager in
/// intercom_core).
class AppUpdater {
  AppUpdater._(this.manager, this.settings, this.package);

  /// Tests: an updater around [manager] (no platform installer).
  @visibleForTesting
  AppUpdater.forTest(this.manager, this.settings, {this.package = 'test'});

  final UpdateManager manager;
  final Settings settings;

  /// The release package this copy is (see [assetSuffix]).
  final String package;

  static const MethodChannel _phone = MethodChannel('p2p_intercom/platform');

  static Future<AppUpdater> create(
    Settings settings,
    IntercomService service,
  ) async {
    final pkg = await _package();
    final dir = Directory(
      '${(await getTemporaryDirectory()).path}/gundil-update',
    );
    final m = UpdateManager(
      enabled: settings.updatesEnabled,
      autoInstall: settings.autoInstallUpdates,
      identity: () => UpdateIdentity(package: pkg, version: appVersion),
      installer: _installerFor(pkg),
      downloadDir: dir,
      isIdle: () => service.conversation == null,
    );
    debugLog('update', 'this copy: $pkg $appVersion on ${osDescription()}');
    return AppUpdater._(m, settings, pkg);
  }

  /// The release package this copy is.
  static Future<String> _package() async {
    if (Platform.isAndroid) {
      String abi = '';
      try {
        abi = await _phone.invokeMethod<String>('supportedAbi') ?? '';
      } catch (_) {}
      return switch (abi) {
        'arm64-v8a' => 'android-arm64-v8a',
        'armeabi-v7a' => 'android-armeabi-v7a',
        'x86_64' => 'android-x86_64',
        _ => 'android-universal',
      };
    }
    if (Platform.isWindows) {
      final dir = File(Platform.resolvedExecutable).parent.path;
      return File('$dir\\unins000.exe').existsSync()
          ? 'windows-x64-setup'
          : 'windows-x64-portable';
    }
    if (Platform.environment['APPIMAGE'] != null) return 'appimage-x86_64';
    // The .deb puts this marker next to the program.
    final dir = File(Platform.resolvedExecutable).parent.path;
    if (File('$dir/.installed-by-deb').existsSync()) return 'deb-amd64';
    return 'linux-x64';
  }

  static UpdateInstaller _installerFor(String pkg) => switch (pkg) {
    'windows-x64-portable' => _ManualInstaller(
      'This is the portable copy: download the new portable zip from the '
      'release page on GitHub and unzip it over this one.',
    ),
    'linux-x64' => _ManualInstaller(
      'Download the new tar.gz (or use the AppImage or the .deb, which '
      'update themselves) from the release page on GitHub.',
    ),
    'windows-x64-setup' => _WindowsInstaller(),
    'appimage-x86_64' => _AppImageInstaller(),
    'deb-amd64' => _DebInstaller(),
    _ => _AndroidInstaller(),
  };

  /// Applies a change made in More → Updates.
  void settingsChanged() {
    manager
      ..enabled = settings.updatesEnabled
      ..autoInstall = settings.autoInstallUpdates;
  }
}

class _ManualInstaller extends UpdateInstaller {
  _ManualInstaller(this.hint);
  final String hint;
  @override
  bool get canInstall => false;
  @override
  String get manualHint => hint;
  @override
  Future<void> install(File file, UpdateOffer offer) async {}
}

/// Android: hands the APK to the system installer (always asks).
class _AndroidInstaller extends UpdateInstaller {
  @override
  bool get canInstall => true;
  @override
  Future<void> install(File file, UpdateOffer offer) async {
    final r = await AppUpdater._phone.invokeMethod<String>('installApk', {
      'path': file.path,
    });
    if (r == 'permission') {
      throw UpdateException(
        'Allow Gundil Intercom to install apps (the settings page just '
        'opened), then press Install again.',
      );
    }
  }
}

/// Windows (installed copy): runs the setup silently; it closes the app,
/// installs and starts the new version. Windows asks for administrator
/// approval, as for any installation.
class _WindowsInstaller extends UpdateInstaller {
  @override
  bool get canInstall => true;

  @override
  Future<void> install(File file, UpdateOffer offer) async {
    await Process.start(file.path, [
      '/VERYSILENT',
      '/SUPPRESSMSGBOXES',
      '/NORESTART',
      '/CLOSEAPPLICATIONS',
    ], mode: ProcessStartMode.detached);
    await Future<void>.delayed(const Duration(seconds: 1));
    exit(0);
  }
}

/// AppImage: replaces the file and starts the new one.
class _AppImageInstaller extends UpdateInstaller {
  @override
  bool get canInstall => true;

  @override
  Future<void> install(File file, UpdateOffer offer) async {
    final target = Platform.environment['APPIMAGE']!;
    final staged = '$target.new';
    try {
      await file.copy(staged);
      await Process.run('chmod', ['755', staged]);
      await File(staged).rename(target);
    } on FileSystemException catch (e) {
      throw UpdateException(
        "Can't replace ${e.path ?? target} (${e.osError?.message ?? e.message}). "
        'Move the AppImage to a folder you can write to.',
      );
    }
    await file.delete();
    await Process.start(target, [], mode: ProcessStartMode.detached);
    exit(0);
  }
}

/// Debian, Ubuntu, Linux Mint (.deb): installs the package with pkexec
/// (the system asks for the password) and starts the new version.
class _DebInstaller extends UpdateInstaller {
  @override
  bool get canInstall => true;

  @override
  String get manualHint =>
      'Install the new .deb from the release page on GitHub '
      '(sudo apt install ./file.deb).';

  @override
  Future<void> install(File file, UpdateOffer offer) async {
    final r = await Process.run('pkexec', [
      'apt-get',
      'install',
      '-y',
      '--allow-downgrades',
      file.absolute.path,
    ]);
    if (r.exitCode != 0) {
      final err = '${r.stderr}'.trim();
      throw UpdateException(
        r.exitCode == 126 || r.exitCode == 127
            ? 'The installation was cancelled. $manualHint'
            : 'apt-get failed (${r.exitCode})${err.isEmpty ? '' : ': $err'}',
      );
    }
    await file.delete();
    await Process.start(
      Platform.resolvedExecutable,
      [],
      mode: ProcessStartMode.detached,
    );
    exit(0);
  }
}
