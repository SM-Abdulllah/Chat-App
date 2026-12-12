import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as zones;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'common.dart';

class NotesPage extends StatelessWidget {
  const NotesPage({super.key, this.folder});
  final RowDoc? folder;
  @override
  Widget build(BuildContext c) {
    final folders = personal.collection('folders');
    final items = folder?.reference.collection('notes') ?? folders;
    Future<void> edit([RowDoc? note]) async {
      if (folder != null) {
        var title = note?.data()['name'] as String? ?? '';
        var body = note?.data()['body'] as String? ?? '';
        final save = await showDialog<bool>(
          context: c,
          builder: (ctx) => AlertDialog(
            scrollable: true,
            title: Text(tr(ctx, note == null ? 'New note' : 'Edit')),
            content: SizedBox(
              width: 460,
              child: Column(
                children: [
                  TextFormField(
                    initialValue: title,
                    maxLength: 180,
                    decoration: InputDecoration(labelText: tr(ctx, 'Title')),
                    onChanged: (v) => title = v,
                  ),
                  TextFormField(
                    initialValue: body,
                    minLines: 5,
                    maxLines: 12,
                    maxLength: 12000,
                    decoration: InputDecoration(
                      hintText: tr(ctx, 'Write a note'),
                    ),
                    onChanged: (v) => body = v,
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
                onPressed: () {
                  if (title.trim().isNotEmpty || body.trim().isNotEmpty) {
                    Navigator.pop(ctx, true);
                  }
                },
                child: Text(tr(ctx, 'Save')),
              ),
            ],
          ),
        );
        if (save == true) {
          await (note?.reference ?? items.doc()).set({
            'name': title.trim().isEmpty
                ? body.trim().split('\n').first.characters.take(50).toString()
                : title.trim(),
            'body': body,
            'updated': FieldValue.serverTimestamp(),
          });
        }
        return;
      }
      final name = await ask(
        c,
        'New folder',
        initial: note?.data()['name'] ?? '',
      );
      if (name == null || !c.mounted) return;
      await (note?.reference ?? items.doc()).set({
        'name': name,
        'updated': FieldValue.serverTimestamp(),
      });
    }

    final body = Scaffold(
      appBar: folder == null ? null : AppBar(title: Text(folder!.get('name'))),
      body: Records(
        items.orderBy('updated', descending: true),
        folder == null ? 'No folders yet' : 'No notes yet',
        (ctx, d) => ListTile(
          leading: Icon(
            folder == null ? Icons.folder_outlined : Icons.article_outlined,
          ),
          title: Text(d.get('name')),
          subtitle: folder == null
              ? null
              : Text(
                  d.get('body'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
          onTap: () => folder == null
              ? Navigator.push(
                  ctx,
                  MaterialPageRoute(builder: (_) => NotesPage(folder: d)),
                )
              : guarded(ctx, () => edit(d)),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => guarded(c, edit),
        icon: const Icon(Icons.add),
        label: Text(tr(c, folder == null ? 'New folder' : 'New note')),
      ),
    );
    return body;
  }
}

final alerts = FlutterLocalNotificationsPlugin();
bool get androidAlerts =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
Future<void> prepareAlerts() async {
  if (!androidAlerts) return;
  zones.initializeTimeZones();
  await alerts.initialize(
    const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    ),
  );
}

class ReminderSync {
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;
  Future<void> _pending = Future.value();
  bool _closed = false;
  void start() {
    if (!androidAlerts) return;
    _subscription = personal
        .collection('events')
        .where('at', isGreaterThan: DateTime.now())
        .snapshots()
        .listen((snapshot) {
          _pending = _pending
              .then((_) async {
                if (_closed) return;
                for (final change in snapshot.docChanges) {
                  final event = change.doc.data();
                  if (event == null) continue;
                  final id = event['alarm'] as int;
                  if (change.type == DocumentChangeType.removed) {
                    await alerts.cancel(id);
                    continue;
                  }
                  final at = (event['at'] as Timestamp).toDate();
                  final when = at.subtract(Duration(minutes: event['minutes']));
                  if (when.isAfter(DateTime.now())) {
                    await scheduleEvent(id, event['title'], at, when);
                  }
                }
              })
              .catchError((Object error) {
                debugPrint('Calendar sync: $error');
              });
        }, onError: (Object e) => debugPrint('Calendar sync: $e'));
  }

  Future<void> close() async {
    _closed = true;
    await _subscription?.cancel();
    await _pending;
  }
}

Future<void> scheduleEvent(
  int id,
  String title,
  DateTime at,
  DateTime when,
) async {
  await alerts.zonedSchedule(
    id,
    title,
    '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}',
    tz.TZDateTime.from(when, tz.UTC),
    const NotificationDetails(
      android: AndroidNotificationDetails(
        'calendar',
        'Calendar',
        importance: Importance.high,
        priority: Priority.high,
      ),
    ),
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
  );
}

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});
  @override
  State<CalendarPage> createState() => _CalendarState();
}

class _CalendarState extends State<CalendarPage> {
  DateTime day = DateTime.now();
  Future<void> add() async {
    final title = await ask(context, 'Title');
    if (title == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (time == null || !mounted) return;
    final choice = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tr(ctx, 'Remind me'),
              style: Theme.of(ctx).textTheme.titleLarge,
            ),
            for (final (offset, label) in [
              (0, 'At event time'),
              (60, '1 hour before'),
              (120, '2 hours before'),
              (-1, 'Custom'),
            ])
              ListTile(
                leading: const Icon(Icons.notifications_outlined),
                title: Text(tr(ctx, label)),
                onTap: () => Navigator.pop(ctx, offset),
              ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    final minutes = choice < 0
        ? await ask(context, 'Minutes before', initial: '15')
        : choice.toString();
    if (minutes == null || !mounted) return;
    final lead = int.tryParse(minutes);
    if (lead == null || lead < 0) {
      throw const FormatException(
        'Enter a positive number of minutes or zero.',
      );
    }
    final when = DateTime(day.year, day.month, day.day, time.hour, time.minute);
    final fire = when.subtract(Duration(minutes: lead));
    if (!fire.isAfter(DateTime.now())) {
      throw const FormatException('Choose a reminder time in the future.');
    }
    final id = Random.secure().nextInt(0x7fffffff);
    final ref = personal.collection('events').doc();
    if (androidAlerts) {
      final allowed = await alerts
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      if (allowed == false) {
        throw StateError(
          'Allow notifications in Android settings to receive reminders.',
        );
      }
      await scheduleEvent(id, title, when, fire);
    }
    try {
      await ref.set({
        'title': title,
        'at': Timestamp.fromDate(when),
        'minutes': lead,
        'alarm': id,
      });
    } catch (_) {
      if (androidAlerts) await alerts.cancel(id);
      rethrow;
    }
  }

  @override
  Widget build(BuildContext c) {
    final start = DateTime(day.year, day.month, day.day);
    return Scaffold(
      body: Column(
        children: [
          Flexible(
            flex: 3,
            child: SingleChildScrollView(
              child: CalendarDatePicker(
                initialDate: day,
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
                onDateChanged: (d) => setState(() => day = d),
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Records(
              personal
                  .collection('events')
                  .where(
                    'at',
                    isGreaterThanOrEqualTo: start,
                    isLessThan: DateTime(day.year, day.month, day.day + 1),
                  )
                  .orderBy('at'),
              'No reminders',
              (ctx, d) {
                final time = TimeOfDay.fromDateTime(
                  (d.get('at') as Timestamp).toDate(),
                );
                return ListTile(
                  leading: const Icon(Icons.event_outlined),
                  title: Text(d.get('title')),
                  subtitle: Text(
                    '${time.format(ctx)} · ${tr(ctx, 'Minutes before')}: ${d.get('minutes')}',
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => guarded(ctx, () async {
                      await d.reference.delete();
                      if (androidAlerts) await alerts.cancel(d.get('alarm'));
                    }),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add_alarm),
        label: Text(tr(c, 'New reminder')),
        onPressed: () => guarded(c, add),
      ),
    );
  }
}
