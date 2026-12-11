import 'dart:convert';
import 'dart:io';

import 'package:intercom_core/intercom_core.dart';
import 'package:test/test.dart';

void main() {
  test('versions compare by number, a pre-release is older', () {
    expect(compareVersions('1.2.3', '1.2.3'), 0);
    expect(compareVersions('v1.2.4', '1.2.3'), greaterThan(0));
    expect(compareVersions('1.10.0', '1.9.9'), greaterThan(0));
    expect(compareVersions('0.2.0+40', '0.2.0'), 0);
    expect(compareVersions('1.0.0-test.1', '1.0.0'), lessThan(0));
    expect(compareVersions('2.0.0', '10.0.0'), lessThan(0));
    expect(compareVersions('1.0.0-beta.2', '1.0.0-beta.1'), greaterThan(0));
    expect(compareVersions('1.0.0-beta.10', '1.0.0-beta.9'), greaterThan(0));
    expect(compareVersions('1.0.0-beta', '1.0.0-beta.1'), lessThan(0));
    expect(compareVersions('1.0.0-alpha.1', '1.0.0-beta.1'), lessThan(0));
    expect(compareVersions('v1.0.0-beta.1+5', '1.0.0-beta.1'), 0);
    expect(compareVersions('1.0.1-beta.1', '1.0.0'), greaterThan(0));
    expect(isPreRelease('1.0.0-beta.1+3'), isTrue);
    expect(isPreRelease('1.0.0+3'), isFalse);
  });

  test('every package has a release file name', () {
    for (final p in [
      'android-arm64-v8a',
      'android-armeabi-v7a',
      'android-x86_64',
      'android-universal',
      'windows-x64-setup',
      'windows-x64-portable',
      'appimage-x86_64',
      'deb-amd64',
      'linux-x64',
    ]) {
      expect(assetSuffix(p), isNotNull, reason: p);
    }
    expect(assetSuffix('ios'), isNull);
  });

  group('with a fake GitHub', () {
    late HttpServer server;
    late Directory dir;
    final apk = utf8.encode('new apk bytes');
    late String sums;
    const name = 'Gundil_Intercom-0.3.0-android-universal.apk';

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('gh-update');
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final base = 'http://127.0.0.1:${server.port}';
      final file = File('${dir.path}/src.apk')..writeAsBytesSync(apk);
      sums = '${await sha256OfFile(file)}  $name\n';
      server.listen((req) async {
        final p = req.uri.path;
        if (p == '/repos/o/r/releases/latest') {
          req.response.write(
            jsonEncode({
              'tag_name': 'v0.3.0',
              'body': 'notes',
              'assets': [
                {
                  'name': name,
                  'size': apk.length,
                  'browser_download_url': '$base/apk',
                },
                {
                  'name': 'SHA256SUMS.txt',
                  'size': sums.length,
                  'browser_download_url': '$base/sums',
                },
              ],
            }),
          );
        } else if (p == '/repos/o/r/releases') {
          Map<String, Object> rel(String v, {bool draft = false}) => {
            'tag_name': 'v$v',
            'draft': draft,
            'prerelease': v.contains('-'),
            'assets': [
              {
                'name': 'Gundil_Intercom-$v-android-universal.apk',
                'size': apk.length,
                'browser_download_url': '$base/apk',
              },
              {
                'name': 'SHA256SUMS.txt',
                'size': 1,
                'browser_download_url': '$base/presums/$v',
              },
            ],
          };
          req.response.write(
            jsonEncode([
              rel('0.5.0-beta.1', draft: true),
              rel('0.4.0-beta.2'),
              rel('0.3.0'),
              rel('0.4.0-beta.1'),
            ]),
          );
        } else if (p.startsWith('/presums/')) {
          final v = p.substring('/presums/'.length);
          req.response.write(
            '${await sha256OfFile(file)}  Gundil_Intercom-$v-android-universal.apk\n',
          );
        } else if (p == '/apk') {
          req.response.add(apk);
        } else if (p == '/sums') {
          req.response.write(sums);
        } else {
          req.response.statusCode = 404;
        }
        await req.response.close();
      });
    });

    tearDown(() async {
      await server.close(force: true);
      await dir.delete(recursive: true);
    });

    GitHubUpdateClient client(String version) => GitHubUpdateClient(
      identity: UpdateIdentity(package: 'android-universal', version: version),
      repo: 'o/r',
      apiBase: 'http://127.0.0.1:${server.port}',
    );

    test('an older copy gets the offer and the checked file', () async {
      final offer = await client('0.2.0').check();
      expect(offer, isNotNull);
      expect(offer!.version, '0.3.0');
      expect(offer.file, name);
      final f = await client(
        '0.2.0',
      ).download(offer, Directory('${dir.path}/dl'));
      expect(await f.readAsBytes(), apk);
    });

    test('a pre-release copy gets the newest pre-release', () async {
      final offer = await client('0.4.0-beta.1').check();
      expect(offer!.version, '0.4.0-beta.2');
      expect(offer.file, 'Gundil_Intercom-0.4.0-beta.2-android-universal.apk');
    });

    test('a production copy gets no pre-release', () async {
      expect(await client('0.3.0').check(), isNull);
    });

    test('the same version gets nothing', () async {
      expect(await client('0.3.0').check(), isNull);
    });
  });
}
