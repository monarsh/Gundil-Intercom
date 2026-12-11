/// Self-update from GitHub: reads the newest release of the app's GitHub
/// repository, picks the file for this device ([UpdateIdentity.package]),
/// and downloads it. Every file is checked against the release's
/// SHA256SUMS.txt.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:pointycastle/export.dart' show SHA256Digest;

import '../debug_log.dart';

/// The GitHub repository the app updates from (`owner/name`). Set at build
/// time with `--dart-define=GUNDIL_GITHUB_REPO=...`.
const String builtInGitHubRepo = String.fromEnvironment(
  'GUNDIL_GITHUB_REPO',
  defaultValue: 'monarsh/Gundil-Intercom',
);

/// The SHA-256 of [name] in a sha256sum list (`<hex>  <name>` lines), or null.
String? sumsLookup(String sums, String name) {
  for (final line in sums.split('\n')) {
    final f = line.trim().split(RegExp(r'\s+'));
    if (f.length == 2) {
      final n = f[1].startsWith('*') ? f[1].substring(1) : f[1];
      if (n == name) return f[0].toLowerCase();
    }
  }
  return null;
}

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
/// named `Gundil_Intercom-<version><suffix>` (tool/collect_release.sh).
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

/// Compares two versions (`1.2.3`, `v1.2.3`, `1.2.3+4`, `1.2.3-beta.2`) by
/// Semantic Versioning precedence: negative when [a] is older than [b]. A
/// pre-release (`1.2.3-beta.1`) is older than its release (`1.2.3`).
int compareVersions(String a, String b) {
  (List<int>, List<String>?) parse(String v) {
    var s = v.trim();
    if (s.startsWith('v')) s = s.substring(1);
    s = s.split('+').first;
    final dash = s.indexOf('-');
    final core = dash < 0 ? s : s.substring(0, dash);
    final pre = dash < 0 ? null : s.substring(dash + 1).split('.');
    final nums = core.split('.').map((p) => int.tryParse(p) ?? 0).toList();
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
  if (xp == null || yp == null) {
    if (xp == null && yp == null) return 0;
    return xp == null ? 1 : -1;
  }
  for (var i = 0; i < xp.length && i < yp.length; i++) {
    final m = int.tryParse(xp[i]), n = int.tryParse(yp[i]);
    final c = (m != null && n != null)
        ? m.compareTo(n)
        : (m != null)
        ? -1
        : (n != null)
        ? 1
        : xp[i].compareTo(yp[i]);
    if (c != 0) return c;
  }
  return xp.length - yp.length;
}

/// True for a pre-release version such as `1.2.3-beta.1`.
bool isPreRelease(String v) => v.split('+').first.contains('-');

class GitHubUpdateClient {
  GitHubUpdateClient({
    required this.identity,
    this.repo = builtInGitHubRepo,
    this.apiBase = 'https://api.github.com',
  });

  final UpdateIdentity identity;
  final String repo, apiBase;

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

  /// The newest release. A production copy only sees production releases
  /// (`releases/latest`). A pre-release copy also sees pre-releases, so
  /// testers move from one pre-release to the next and then to production.
  Future<Map<Object?, Object?>> _newestRelease() async {
    if (!isPreRelease(identity.version)) {
      final Object? j = jsonDecode(
        await _getText('$apiBase/repos/$repo/releases/latest', json: true),
      );
      if (j is! Map) throw UpdateException('GitHub sent an unknown answer');
      return j;
    }
    final Object? list = jsonDecode(
      await _getText('$apiBase/repos/$repo/releases?per_page=30', json: true),
    );
    if (list is! List) throw UpdateException('GitHub sent an unknown answer');
    Map<Object?, Object?>? best;
    for (final r in list) {
      if (r is! Map || r['draft'] == true) continue;
      final tag = '${r['tag_name'] ?? ''}';
      if (tag.isEmpty) continue;
      if (best == null || compareVersions(tag, '${best['tag_name']}') > 0) {
        best = r;
      }
    }
    if (best == null) throw UpdateException('no release on GitHub yet');
    return best;
  }

  /// The newest release's offer for this device, or null when this copy is
  /// up to date. Throws [UpdateException].
  Future<UpdateOffer?> check() async {
    final suffix = assetSuffix(identity.package);
    if (suffix == null) {
      throw UpdateException('no release file for ${identity.package}');
    }
    final j = await _newestRelease();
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
    final sha = sumsLookup(sums, name);
    if (sha == null) throw UpdateException('$name is not in SHA256SUMS.txt');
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
