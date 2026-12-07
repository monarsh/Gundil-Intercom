import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:p2p_intercom/src/app_log.dart';
import 'package:p2p_intercom/src/intercom_service.dart';
import 'package:p2p_intercom/ui/debug_log_page.dart';

void main() {
  testWidgets('the debug log shows, filters, copies and saves', (tester) async {
    final service = IntercomService(
      selfId: 'me',
      name: 'Me',
      audio: FakeAudioEngine(),
      enableDiscovery: false,
    );
    DebugLog.instance
      ..printer = null
      ..clear();
    debugLog('update', 'release 9.9.9 offers a file');
    debugLog('video', 'camera on');
    debugLog('app', 'Network changed');

    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    String? savedName, saved;
    DebugLogPage.debugSave = (name, bytes) async {
      savedName = name;
      saved = utf8.decode(bytes);
      return name;
    };
    addTearDown(() => DebugLogPage.debugSave = null);

    await tester.pumpWidget(MaterialApp(home: DebugLogPage(service: service)));
    expect(find.textContaining('[update] release 9.9.9'), findsOne);
    expect(find.textContaining('[app] Network changed'), findsOne);

    await tester.tap(find.text('Video'));
    await tester.pump();
    expect(find.textContaining('[video]'), findsOne);
    expect(find.textContaining('[update]'), findsNothing);

    await tester.tap(find.text('Updates'));
    await tester.pump();
    expect(find.textContaining('[update]'), findsOne);
    expect(find.textContaining('[app]'), findsNothing);

    // New lines show up by themselves.
    debugLog('update', 'downloading');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('[update] downloading'), findsOne);

    await tester.tap(find.byTooltip('Copy'));
    await tester.pump();
    expect(copied, startsWith('Gundil Intercom $appVersion debug log\n'));
    expect(copied, contains('[update] release 9.9.9'));

    await tester.tap(find.byTooltip('Save to a file'));
    await tester.pump();
    expect(savedName, matches(r'^gundil-intercom-log-\d{8}-\d{4}\.txt$'));
    expect(saved, contains('[update] downloading'));
    expect(find.text('Log saved'), findsOne);

    expect(detailedLog, isFalse);
    await tester.tap(find.byTooltip('More'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Detailed log'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(detailedLog, isTrue);
    detailedLog = false;

    await tester.tap(find.byTooltip('More'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Clear'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('All'));
    await tester.pump();
    expect(find.textContaining('[update]'), findsNothing);
    expect(find.textContaining('log cleared'), findsOne);
  });
}
