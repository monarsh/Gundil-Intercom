/// The backup file of the peers and cameras lists (see
/// [IntercomCore.exportContacts] and [IntercomCore.importContacts]).
library;

/// What a backup file says it is, so another JSON file isn't taken for one.
const String contactsFormat = 'gundil-intercom-contacts';

/// What [IntercomCore.importContacts] did.
class ContactsImport {
  const ContactsImport({
    this.peersAdded = 0,
    this.camerasAdded = 0,
    this.skipped = 0,
    this.camerasWithoutLogin = 0,
    this.hadPeers = true,
    this.hadCameras = true,
  });

  final int peersAdded, camerasAdded;

  /// Entries already in the list (or this device itself), left as they are.
  final int skipped;

  /// Added cameras whose passwords weren't in the file: edit them to add
  /// the passwords.
  final int camerasWithoutLogin;

  /// Which lists the file had (a peers list, a cameras list, or both).
  final bool hadPeers, hadCameras;

  @override
  String toString() {
    String n(int count, String one, String many) =>
        '$count ${count == 1 ? one : many}';
    final added = [
      if (hadPeers || !hadCameras) n(peersAdded, 'peer', 'peers'),
      if (hadCameras) n(camerasAdded, 'camera', 'cameras'),
    ].join(' and ');
    return [
      'Added $added.',
      if (skipped > 0)
        '${n(skipped, 'entry was', 'entries were')} already in the list.',
      if (camerasWithoutLogin > 0)
        '${n(camerasWithoutLogin, 'camera has', 'cameras have')} no password: '
            'edit to add it.',
    ].join(' ');
  }
}
