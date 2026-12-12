import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import '../services/chat_service.dart';
import 'common.dart';

Future<Set<String>?> selectPeople(
  BuildContext c,
  Set<String> initial, {
  String title = 'Selected people',
}) async {
  final threads = await ChatService.conversationsStream().first;
  final people = <String, String>{};
  for (final t in threads.docs) {
    for (final id in t.get('memberIds')) {
      if (id != me.uid) people[id] = t.get('memberNames')[id] ?? 'Chat member';
    }
  }
  if (!c.mounted) return null;
  final chosen = initial.intersection(people.keys.toSet());
  return showDialog<Set<String>>(
    context: c,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) => AlertDialog(
        title: Text(tr(ctx, title)),
        content: SizedBox(
          width: 360,
          child: ListView(
            shrinkWrap: true,
            children: [
              if (people.isEmpty) Text(tr(ctx, 'Start a chat or join a group')),
              for (final e in people.entries)
                CheckboxListTile(
                  title: Text(e.value),
                  subtitle: Text(
                    e.key,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  value: chosen.contains(e.key),
                  onChanged: (v) => refresh(() {
                    if (v == true) {
                      chosen.add(e.key);
                    } else {
                      chosen.remove(e.key);
                    }
                  }),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr(ctx, 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, chosen),
            child: Text(tr(ctx, 'Save')),
          ),
        ],
      ),
    ),
  );
}

class StoriesPage extends StatefulWidget {
  const StoriesPage(this.threads, {super.key});
  final List<RowDoc> threads;
  @override
  State<StoriesPage> createState() => _StoriesState();
}

class _StoriesState extends State<StoriesPage> {
  late final feed = db
      .collection('stories')
      .where('audience', arrayContains: me.uid)
      .snapshots();
  Timer? timer;

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> compose() async {
    final original = await personal.get();
    if (!mounted) return;
    final audience = await selectPeople(
      context,
      Set.from(original.data()?['closeFriends'] ?? []),
      title: 'Audience',
    );
    if (audience == null || !mounted) return;
    var caption = '';
    var days = 1;
    Uint8List? image;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => AlertDialog(
          scrollable: true,
          title: Text(tr(ctx, 'New story')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                audience.isEmpty
                    ? tr(ctx, 'Only me')
                    : '${tr(ctx, "Selected people")} · ${audience.length}',
              ),
              if (image != null) Image.memory(image!, height: 130),
              TextField(
                maxLength: 800,
                maxLines: 2,
                decoration: InputDecoration(labelText: tr(ctx, 'Caption')),
                onChanged: (value) => refresh(() => caption = value.trim()),
              ),
              DropdownButtonFormField<int>(
                value: days,
                decoration: InputDecoration(labelText: tr(ctx, 'Days')),
                items: [
                  for (var i = 1; i <= 7; i++)
                    DropdownMenuItem(value: i, child: Text('$i')),
                ],
                onChanged: (v) => refresh(() => days = v!),
              ),
              TextButton.icon(
                icon: Icon(
                  image == null ? Icons.image_outlined : Icons.check_circle,
                ),
                label: Text(tr(ctx, 'Photo')),
                onPressed: () => guarded(ctx, () async {
                  final file = await ImagePicker().pickImage(
                    source: ImageSource.gallery,
                    maxWidth: 1080,
                    imageQuality: 68,
                  );
                  if (file == null) return;
                  if (await file.length() > 819200) {
                    throw StateError('Choose a smaller photo.');
                  }
                  final bytes = await file.readAsBytes();
                  if (ctx.mounted) refresh(() => image = bytes);
                }),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(tr(ctx, 'Cancel')),
            ),
            FilledButton(
              onPressed: image == null && caption.isEmpty
                  ? null
                  : () => Navigator.pop(ctx, true),
              child: Text(tr(ctx, 'Publish')),
            ),
          ],
        ),
      ),
    );
    if (confirm != true) return;
    final story = db.collection('stories').doc(), batch = db.batch();
    batch.set(story, {
      'owner': me.uid,
      'audience': [me.uid, ...audience],
      'created': FieldValue.serverTimestamp(),
      'expires': Timestamp.fromDate(
        DateTime.now()
            .add(Duration(days: days))
            .subtract(const Duration(seconds: 3)),
      ),
    });
    batch.set(story.collection('content').doc('post'), {
      'caption': caption,
      'name': me.displayName ?? 'Chat member',
      if (image != null) 'photo': Blob(image!),
    });
    await batch.commit();
  }

  Future<void> open(RowDoc doc) async {
    final owner = doc.get('owner') == me.uid;
    final content = await doc.reference
        .collection('content')
        .doc('post')
        .get(const GetOptions(source: Source.server));
    if (!owner) {
      await doc.reference.collection('views').doc(me.uid).set({
        'time': FieldValue.serverTimestamp(),
        'name': me.displayName ?? 'Chat member',
      });
    }
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => _StoryDetail(doc, content.data()!)),
    );
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    body: StreamBuilder(
      stream: feed,
      builder: (ctx, s) {
        if (s.hasError) return Center(child: Text(s.error.toString()));
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        final posts =
            (s.data?.docs ?? [])
                .where(
                  (d) => (d.get('expires') as Timestamp).toDate().isAfter(
                    DateTime.now(),
                  ),
                )
                .toList()
              ..sort(
                (a, b) =>
                    (b.get('expires') as Timestamp).compareTo(a.get('expires')),
              );
        timer?.cancel();
        if (posts.isNotEmpty) {
          timer = Timer(
            (posts.last.get('expires') as Timestamp).toDate().difference(
              DateTime.now(),
            ),
            () {
              if (mounted) setState(() {});
            },
          );
        }
        final names = <String, String>{};
        for (final thread in widget.threads) {
          names.addAll(
            Map<String, String>.from(thread.data()['memberNames'] ?? {}),
          );
        }
        return posts.isEmpty
            ? Center(child: Text(tr(c, 'No stories yet')))
            : ListView(
                padding: const EdgeInsets.only(bottom: 96),
                children: [
                  for (final p in posts)
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: const Color(0xff12695f),
                        foregroundColor: Colors.white,
                        child: Icon(
                          p.get('owner') == me.uid
                              ? Icons.person
                              : Icons.play_arrow_rounded,
                        ),
                      ),
                      title: Text(
                        p.get('owner') == me.uid
                            ? tr(c, 'My story')
                            : names[p.get('owner')] ?? tr(c, 'Stories'),
                      ),
                      subtitle: Text(
                        '${tr(c, "Expires")} · ${MaterialLocalizations.of(c).formatMediumDate((p.get("expires") as Timestamp).toDate())} · ${TimeOfDay.fromDateTime((p.get("expires") as Timestamp).toDate()).format(c)}',
                      ),
                      onTap: () => guarded(c, () => open(p)),
                      trailing: const Icon(Icons.chevron_right),
                    ),
                ],
              );
      },
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => guarded(c, compose),
      icon: const Icon(Icons.add),
      label: Text(tr(c, 'New story')),
    ),
  );
}

class _StoryDetail extends StatefulWidget {
  const _StoryDetail(this.doc, this.body);
  final RowDoc doc;
  final Map<String, dynamic> body;
  @override
  State<_StoryDetail> createState() => _StoryDetailState();
}

class _StoryDetailState extends State<_StoryDetail> {
  Timer? expiry;
  @override
  void initState() {
    super.initState();
    expiry = Timer(
      (widget.doc.get('expires') as Timestamp).toDate().difference(
        DateTime.now(),
      ),
      () {
        if (mounted) Navigator.maybePop(context);
      },
    );
  }

  @override
  void dispose() {
    expiry?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => StreamBuilder(
    stream: widget.doc.reference.snapshots(),
    builder: (ctx, s) {
      final data = s.data?.data();
      if (s.hasError || data == null || !data['audience'].contains(me.uid)) {
        return Scaffold(appBar: AppBar(), body: const SizedBox());
      }
      final owner = data['owner'] == me.uid;
      return Scaffold(
        appBar: AppBar(
          title: Text(widget.body['name']),
          actions: [
            if (owner)
              IconButton(
                tooltip: tr(c, 'Audience'),
                icon: const Icon(Icons.manage_accounts),
                onPressed: () => guarded(c, () async {
                  final ids = await selectPeople(c, Set.from(data['audience']));
                  if (ids != null) {
                    await widget.doc.reference.update({
                      'audience': [me.uid, ...ids],
                    });
                  }
                }),
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (widget.body['photo'] is Blob)
              Image.memory((widget.body['photo'] as Blob).bytes),
            Text(
              widget.body['caption'],
              style: Theme.of(c).textTheme.headlineSmall,
            ),
            if (owner) ...[
              const Divider(),
              Text(tr(c, 'Viewers')),
              SizedBox(
                height: 260,
                child: Records(
                  widget.doc.reference.collection('views'),
                  'No views yet',
                  (ctx, d) => ListTile(
                    leading: const Icon(Icons.visibility_outlined),
                    title: Text(d.get('name')),
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    },
  );
}
