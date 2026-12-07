/// The backup file of the peers list (see [IntercomCore.exportContacts] and
/// [IntercomCore.importContacts]).
library;

/// What a backup file says it is, so another JSON file isn't taken for one.
/// (The same as the old Gundil Intercom app: its peers lists load here.)
const String contactsFormat = 'gundil-intercom-contacts';

/// What [IntercomCore.importContacts] did.
class ContactsImport {
  const ContactsImport({this.peersAdded = 0, this.skipped = 0});

  final int peersAdded;

  /// Entries already in the list (or this device itself), left as they are.
  final int skipped;

  @override
  String toString() {
    String n(int count, String one, String many) =>
        '$count ${count == 1 ? one : many}';
    return [
      'Added ${n(peersAdded, 'peer', 'peers')}.',
      if (skipped > 0)
        '${n(skipped, 'entry was', 'entries were')} already in the list.',
    ].join(' ');
  }
}
