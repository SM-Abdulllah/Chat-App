import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../widgets/media_actions.dart';
import 'common.dart';
import 'stories.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(
      title: Text(tr(c, 'Profile')),
      actions: const [LanguageButton()],
    ),
    body: StreamBuilder(
      stream: personal.snapshots(),
      builder: (ctx, s) {
        final data = s.data?.data() ?? {};
        final image = data['photo'] as String?;
        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Center(
              child: CircleAvatar(
                radius: 46,
                backgroundImage: image == null
                    ? null
                    : MemoryImage(base64Decode(image)),
                child: image == null
                    ? const Icon(Icons.person, size: 48)
                    : null,
              ),
            ),
            TextButton.icon(
              onPressed: () => choosePhoto(ctx),
              icon: const Icon(Icons.photo_camera_outlined),
              label: Text(tr(ctx, 'Change photo')),
            ),
            ListTile(
              title: Text(tr(ctx, 'Username')),
              subtitle: Text(data['username'] ?? me.displayName ?? ''),
            ),
            ListTile(
              title: Text(tr(ctx, 'Email Address')),
              subtitle: Text(me.email ?? ''),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.star_outline_rounded),
              title: Text(tr(ctx, 'Close friends')),
              trailing: Text('${(data['closeFriends'] as List?)?.length ?? 0}'),
              onTap: () => guarded(ctx, () async {
                final selected = await selectPeople(
                  ctx,
                  Set<String>.from(data['closeFriends'] ?? []),
                  title: 'Close friends',
                );
                if (selected != null) {
                  await personal.set({
                    'closeFriends': selected.toList(),
                    'email': me.email,
                    'username':
                        data['username'] ?? me.displayName ?? 'Chat member',
                  }, SetOptions(merge: true));
                }
              }),
            ),
          ],
        );
      },
    ),
  );
}

class DetailsPage extends StatelessWidget {
  const DetailsPage(this.thread, {super.key});
  final RowDoc thread;
  @override
  Widget build(BuildContext c) => StreamBuilder(
    stream: thread.reference.snapshots(),
    builder: (ctx, s) {
      final data = s.data?.data() ?? thread.data();
      final names = Map<String, dynamic>.from(data['memberNames']);
      final group = data['type'] == 'group';
      final members = List<String>.from(data['memberIds']);
      final other = members.where((v) => v != me.uid).firstOrNull;
      return Scaffold(
        appBar: AppBar(
          title: Text(group ? data['title'] : names[other] ?? 'Chat'),
        ),
        body: ListView(
          children: [
            if (group)
              ListTile(
                leading: const Icon(Icons.link),
                title: Text(tr(ctx, 'Copy invite link')),
                onTap: () async {
                  await Clipboard.setData(
                    ClipboardData(
                      text:
                          'https://flutter-chat-app-220b2.web.app/join?code=${data['inviteCode']}',
                    ),
                  );
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(content: Text(tr(ctx, 'Link copied'))),
                    );
                  }
                },
              ),
            if (group && me.uid == data['createdBy'])
              ListTile(
                leading: const Icon(Icons.person_add_alt),
                title: Text(tr(ctx, 'Add member')),
                onTap: () => guarded(ctx, () async {
                  final email = await ask(ctx, 'Email Address');
                  if (email == null) return;
                  final contact = await db
                      .collection('userEmails')
                      .doc(email.trim().toLowerCase())
                      .get();
                  if (!contact.exists) throw StateError('Account not found.');
                  final id = contact.get('uid');
                  await thread.reference.update({
                    'memberIds': FieldValue.arrayUnion([id]),
                    'memberNames.$id': contact.get('username'),
                  });
                }),
              ),
            if (group)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text('${tr(ctx, 'Members')} · ${members.length}'),
              ),
            for (final id in group ? members : [if (other != null) other])
              ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                title: Text(names[id] ?? 'Chat member'),
                subtitle: Text(id),
                trailing: group && id == data['createdBy']
                    ? Text(tr(ctx, 'Admin'))
                    : null,
              ),
          ],
        ),
      );
    },
  );
}
