import 'package:flutter/material.dart';
import 'package:intercom_core/intercom_core.dart';

import '../src/app_updater.dart';

/// More (⋮) → Updates: status, Check now, Install, and automatic install.
/// Updates come from the GitHub releases of [builtInGitHubRepo].
Future<void> showUpdatesDialog(BuildContext context, AppUpdater u) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => _UpdatesDialog(updater: u),
  );
}

/// One line for the Settings list, e.g. "Up to date (1.9.1)".
String updateSummary(AppUpdater u) {
  final m = u.manager;
  if (!u.settings.updatesEnabled) return 'Off';
  final o = m.offer;
  return switch (m.state) {
    UpdateState.checking => 'Checking…',
    UpdateState.downloading => 'Downloading ${o?.version ?? ''}…',
    UpdateState.ready || UpdateState.available when o != null =>
      'Update ${o.version} available',
    UpdateState.installing => 'Installing…',
    UpdateState.failed => 'Last check failed',
    UpdateState.upToDate => 'Up to date ($appVersion)',
    _ => 'This is $appVersion',
  };
}

class _UpdatesDialog extends StatefulWidget {
  const _UpdatesDialog({required this.updater});
  final AppUpdater updater;
  @override
  State<_UpdatesDialog> createState() => _UpdatesDialogState();
}

class _UpdatesDialogState extends State<_UpdatesDialog> {
  AppUpdater get u => widget.updater;
  UpdateManager get m => u.manager;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<void>(
      stream: m.changes,
      builder: (context, _) {
        final o = m.offer;
        final busy =
            m.state == UpdateState.checking ||
            m.state == UpdateState.downloading ||
            m.state == UpdateState.installing;
        return AlertDialog(
          title: const Text('Updates'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('This is Gundil Intercom $appVersion (${u.package}).'),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Check for updates'),
                  subtitle: const Text(
                    'Asks GitHub ($builtInGitHubRepo) a minute after start '
                    'and every 6 hours.',
                  ),
                  value: u.settings.updatesEnabled,
                  onChanged: (v) => setState(() {
                    u.settings.updatesEnabled = v;
                    u.settingsChanged();
                  }),
                ),
                if (u.settings.updatesEnabled && m.installer.canInstall)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Install automatically'),
                    subtitle: const Text(
                      'Downloads and installs a new version when no call '
                      'is on.',
                    ),
                    value: u.settings.autoInstallUpdates,
                    onChanged: (v) => setState(() {
                      u.settings.autoInstallUpdates = v;
                      u.settingsChanged();
                    }),
                  ),
                if (u.settings.updatesEnabled) ...[
                  const SizedBox(height: 8),
                  _status(context, o),
                  if (m.state == UpdateState.downloading && m.total > 0) ...[
                    const SizedBox(height: 8),
                    LinearProgressIndicator(value: m.received / m.total),
                    Text(
                      '${(m.received / 1048576).toStringAsFixed(1)} of '
                      '${(m.total / 1048576).toStringAsFixed(1)} MB',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                  if (m.lastCheck != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Last check: ${TimeOfDay.fromDateTime(m.lastCheck!).format(context)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                ],
              ],
            ),
          ),
          actions: [
            if (u.settings.updatesEnabled)
              TextButton(
                onPressed: busy ? null : () => m.check(),
                child: const Text('Check now'),
              ),
            if (m.installable)
              FilledButton(
                onPressed: busy ? null : () => m.installNow(),
                child: Text('Update to ${o!.version}'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Widget _status(BuildContext context, UpdateOffer? o) {
    final style = Theme.of(context).textTheme.bodyMedium;
    switch (m.state) {
      case UpdateState.checking:
        return const Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 12),
            Text('Asking GitHub…'),
          ],
        );
      case UpdateState.failed:
        return Text(
          'Problem: ${m.error}',
          style: style?.copyWith(color: Theme.of(context).colorScheme.error),
        );
      case UpdateState.upToDate:
        return Text('Up to date.', style: style);
      case UpdateState.installing:
        return Text('Installing…', style: style);
      default:
    }
    if (o == null) {
      return Text(
        'Not checked yet. It checks a minute after start.',
        style: style,
      );
    }
    final size = o.size > 0
        ? ' (${(o.size / 1048576).toStringAsFixed(1)} MB)'
        : '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Version ${o.version} is available$size.',
          style: style?.copyWith(fontWeight: FontWeight.w600),
        ),
        if (!m.installable)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(m.installer.manualHint, style: style),
          ),
        if (u.settings.autoInstallUpdates && m.installable)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'It installs by itself when no call is on.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}
