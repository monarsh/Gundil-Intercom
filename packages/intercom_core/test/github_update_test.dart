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
    const name = 'Gundil_New_Intercom-0.3.0-android-universal.apk';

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
      releaseKey: '',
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

    test('the same version gets nothing', () async {
      expect(await client('0.3.0').check(), isNull);
    });

    test('a release signed with another key is refused', () async {
      final c = GitHubUpdateClient(
        identity: const UpdateIdentity(
          package: 'android-universal',
          version: '0.2.0',
        ),
        repo: 'o/r',
        // Some P-256 public key; the release has no signature at all.
        releaseKey:
            'BGsX0fLhLEJH+Lzm5WOkQPJ3A+jdZoW+4tZtvbhPJ1V7sxhHsy0X9b3JCn5DfQ'
            'yEJ2jvBNyRK4wP0ZZvvcbRaJc=',
        apiBase: 'http://127.0.0.1:${server.port}',
      );
      await expectLater(c.check(), throwsA(isA<UpdateException>()));
    });
  });
}
