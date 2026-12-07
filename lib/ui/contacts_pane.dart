import 'package:flutter/material.dart';

import '../src/intercom_service.dart';
import 'peer_list.dart';

/// The side list: intercoms (Everyone, groups, peers).
class ContactsPane extends StatelessWidget {
  const ContactsPane({
    super.key,
    required this.service,
    required this.onAddPeer,
  });

  final IntercomService service;
  final VoidCallback onAddPeer;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ListenableBuilder(
          listenable: service,
          builder: (context, _) {
            final online = service.entries.where((e) => e.online).length;
            return ListTile(
              dense: true,
              leading: const Icon(Icons.people),
              title: Text('Peers · $online online'),
            );
          },
        ),
        const Divider(height: 1),
        Expanded(
          child: PeerList(service: service, onAddPeer: onAddPeer),
        ),
      ],
    );
  }
}
