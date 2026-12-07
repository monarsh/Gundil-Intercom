/// Self-update from GitHub: reads the newest release of the app's GitHub
/// repository, picks the file for this device ([UpdateIdentity.package]),
/// and downloads it. Every file is checked against the release's
/// SHA256SUMS.txt; when the build has a release key, that list must also
/// carry a good signature (release_signature.dart).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:pointycastle/export.dart' show SHA256Digest;

import '../debug_log.dart';
import 'release_signature.dart';

/// The GitHub repository the app updates from (`owner/name`). Set at build
/// time with `--dart-define=GUNDIL_GITHUB_REPO=...`.
const String builtInGitHubRepo = String.fromEnvironment(
  'GUNDIL_GITHUB_REPO',
  defaultValue: 'monarsh/Gundil-New-Intercom',
);

class UpdateException implements Exception {
  UpdateException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// What this installed copy is.
class UpdateIdentity {
  const UpdateIdentity({required this.package, required this.version});

  /// e.g. `android-arm64-v8a`, `windows-x64-setup`, `appimage-x86_64`,
  /// `deb-amd64` (see [assetSuffix]).
  final String package;

  /// The installed version, e.g. `1.2.3`.
  final String version;
}

/// The end of the release file name of each package. Release files are
/// named `Gundil_New_Intercom-<version><suffix>` (tool/collect_release.sh).
String? assetSuffix(String package) => switch (package) {
  'android-arm64-v8a' => '-android-arm64-v8a.apk',
  'android-armeabi-v7a' => '-android-armeabi-v7a.apk',
  'android-x86_64' => '-android-x86_64.apk',
  'android-universal' => '-android-universal.apk',
  'windows-x64-setup' => '-windows-x64-setup.exe',
  'windows-x64-portable' => '-windows-x64-portable.zip',
  'appimage-x86_64' => '-linux-x86_64.AppImage',
  'deb-amd64' => '-linux-amd64.deb',
  'linux-x64' => '-linux-x64.tar.gz',
  _ => null,
};

/// A newer release for this device.
class UpdateOffer {
  UpdateOffer({
    required this.version,
    required this.file,
    required this.url,
    required this.size,
    required this.sha256,
    this.notes = '',
    this.page = '',
  });

  final String version, file, url, sha256, notes, page;
  final int size;
}

/// Compares two versions (`1.2.3`, `v1.2.3`, `1.2.3+4`): negative when [a]
/// is older than [b]. A pre-release (`1.2.3-test.1`) is older than the
/// release.
int compareVersions(String a, String b) {
  (List<int>, bool) parse(String v) {
    var s = v.trim();
    if (s.startsWith('v')) s = s.substring(1);
    s = s.split('+').first;
    final pre = s.contains('-');
    final nums = s
        .split('-')
        .first
        .split('.')
        .map((p) => int.tryParse(p) ?? 0)
        .toList();
    while (nums.length < 3) {
      nums.add(0);
    }
    return (nums, pre);
  }

  final (x, xp) = parse(a);
  final (y, yp) = parse(b);
  for (var i = 0; i < 3; i++) {
    if (x[i] != y[i]) return x[i] - y[i];
  }
  if (xp == yp) return 0;
  return xp ? -1 : 1;
}

class GitHubUpdateClient {
  GitHubUpdateClient({
    required this.identity,
    this.repo = builtInGitHubRepo,
    this.releaseKey = builtInReleaseKey,
    this.apiBase = 'https://api.github.com',
  });

  final UpdateIdentity identity;
  final String repo, releaseKey, apiBase;

  /// A download that receives nothing for this long fails.
  static Duration stallTimeout = const Duration(seconds: 30);

  void _log(String m) => debugLog('update', m);

  HttpClient _http() =>
      HttpClient()..connectionTimeout = const Duration(seconds: 20);

  Future<String> _getText(String url, {bool json = false}) async {
    final client = _http();
    try {
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set('User-Agent', 'gundil-new-intercom');
      if (json) req.headers.set('Accept', 'application/vnd.github+json');
      final resp = await req.close().timeout(const Duration(seconds: 30));
      final body = await utf8.decodeStream(resp);
      if (resp.statusCode == 404) {
        throw UpdateException('no release on GitHub yet');
      }
      if (resp.statusCode != 200) {
        throw UpdateException('GitHub answered HTTP ${resp.statusCode}');
      }
      return body;
    } on SocketException catch (e) {
      throw UpdateException(
        'GitHub is not reachable (${e.osError?.message ?? e.message})',
      );
    } on TimeoutException {
      throw UpdateException('GitHub did not answer');
    } finally {
      client.close(force: true);
    }
  }

  /// The newest release's offer for this device, or null when this copy is
  /// up to date. Throws [UpdateException].
  Future<UpdateOffer?> check() async {
    final suffix = assetSuffix(identity.package);
    if (suffix == null) {
      throw UpdateException('no release file for ${identity.package}');
    }
    final body = await _getText(
      '$apiBase/repos/$repo/releases/latest',
      json: true,
    );
    final Object? j = jsonDecode(body);
    if (j is! Map) throw UpdateException('GitHub sent an unknown answer');
    final tag = '${j['tag_name'] ?? ''}';
    final version = tag.startsWith('v') ? tag.substring(1) : tag;
    if (version.isEmpty) throw UpdateException('the release has no version');
    if (compareVersions(version, identity.version) <= 0) {
      _log('newest release $version: nothing to install');
      return null;
    }
    final assets = <String, Map<Object?, Object?>>{
      for (final a in (j['assets'] as List? ?? const []))
        if (a is Map) '${a['name']}': a,
    };
    final name = assets.keys.where((n) => n.endsWith(suffix)).firstOrNull;
    if (name == null) {
      throw UpdateException('release $version has no file for this device');
    }
    final sumsAsset = assets['SHA256SUMS.txt'];
    if (sumsAsset == null) {
      throw UpdateException('release $version has no SHA256SUMS.txt');
    }
    final sums = await _getText('${sumsAsset['browser_download_url']}');
    final sigAsset = assets['SHA256SUMS.txt.sig'];
    final sig = sigAsset == null
        ? null
        : await _getText('${sigAsset['browser_download_url']}');
    final sha = sumsLookup(sums, name);
    if (sha == null) throw UpdateException('$name is not in SHA256SUMS.txt');
    final problem = releaseProblem(
      key: releaseKey,
      sums: sums,
      sig: sig,
      asset: name,
      sha256: sha,
    );
    if (problem != null) {
      _log('refused $version: $problem');
      throw UpdateException('version $version refused: $problem');
    }
    final a = assets[name]!;
    _log('release $version offers $name');
    return UpdateOffer(
      version: version,
      file: name,
      url: '${a['browser_download_url']}',
      size: (a['size'] as num?)?.toInt() ?? 0,
      sha256: sha,
      notes: '${j['body'] ?? ''}',
      page: '${j['html_url'] ?? ''}',
    );
  }

  /// Downloads [offer] into [dir] (resumes a partial download) and checks
  /// its SHA-256. Returns the file.
  Future<File> download(
    UpdateOffer offer,
    Directory dir, {
    void Function(int received, int total)? onProgress,
  }) async {
    await dir.create(recursive: true);
    final done = File('${dir.path}/${offer.file}');
    if (await done.exists() && await sha256OfFile(done) == offer.sha256) {
      return done;
    }
    final part = File('${done.path}.part');
    _log('downloading ${offer.file}');
    final client = _http();
    try {
      var offset = await part.exists() ? await part.length() : 0;
      if (offset >= offer.size) offset = 0;
      final req = await client.getUrl(Uri.parse(offer.url));
      req.headers.set('User-Agent', 'gundil-new-intercom');
      if (offset > 0) req.headers.set('Range', 'bytes=$offset-');
      final resp = await req.close();
      if (resp.statusCode == 200) {
        offset = 0; // The whole file.
      } else if (resp.statusCode != 206) {
        throw UpdateException('download failed (HTTP ${resp.statusCode})');
      }
      final sink = part.openWrite(
        mode: offset == 0 ? FileMode.write : FileMode.append,
      );
      var pos = offset;
      try {
        await for (final chunk in resp.timeout(stallTimeout)) {
          sink.add(chunk);
          pos += chunk.length;
          onProgress?.call(pos, offer.size);
        }
      } on TimeoutException {
        throw UpdateException('the download stopped');
      } finally {
        await sink.close();
      }
    } on SocketException catch (e) {
      throw UpdateException(
        'download failed (${e.osError?.message ?? e.message})',
      );
    } finally {
      client.close(force: true);
    }
    if (await sha256OfFile(part) != offer.sha256) {
      await part.delete();
      throw UpdateException('the downloaded file is damaged (SHA-256)');
    }
    if (await done.exists()) await done.delete();
    return part.rename(done.path);
  }
}

/// The SHA-256 of [f], as lowercase hex.
Future<String> sha256OfFile(File f) async {
  final d = SHA256Digest();
  await for (final chunk in f.openRead()) {
    final b = chunk is Uint8List ? chunk : Uint8List.fromList(chunk);
    d.update(b, 0, b.length);
  }
  final out = Uint8List(32);
  d.doFinal(out, 0);
  return [for (final b in out) b.toRadixString(16).padLeft(2, '0')].join();
}
