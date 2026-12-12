import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import '../features/common.dart';
import '../features/stories.dart';
import '../features/organizer.dart';
import '../features/profile.dart';
import 'package:chat_app/services/chat_service.dart';
import 'package:chat_app/widgets/chat_messages.dart';
import 'package:chat_app/widgets/new_message.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _knownConversationTimes = <String, int>{};
  late final _conversations = ChatService.conversationsStream();

  String? _selectedConversationId;
  var _isConversationActionRunning = false;
  var _hasLoadedConversations = false;

  int tab = 0;
  final tabs = ['Chats', 'Stories', 'Calendar', 'Notes'];
  StreamSubscription<Uri>? links;
  Uri? lastInvite;
  final reminders = ReminderSync();
  @override
  void initState() {
    super.initState();
    reminders.start();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (kIsWeb) {
        handleInvite(Uri.base);
      } else {
        links = AppLinks().uriLinkStream.listen(handleInvite);
        final uri = await AppLinks().getInitialLink();
        if (uri != null && mounted) handleInvite(uri);
      }
    });
  }

  void handleInvite(Uri uri) async {
    final code = uri.queryParameters['code'];
    if (uri.host != 'flutter-chat-app-220b2.web.app' ||
        uri.path != '/join' ||
        code == null ||
        !RegExp(r'^[A-Z2-9]{8}$').hasMatch(code) ||
        uri == lastInvite) {
      return;
    }
    lastInvite = uri;
    final join = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr(ctx, 'Join group')),
        content: Text(code),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr(ctx, 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr(ctx, 'Join group')),
          ),
        ],
      ),
    );
    lastInvite = null;
    if (join == true && mounted) {
      setState(() => tab = 0);
      await _runConversationAction(
        () => ChatService.joinConversationByCode(code),
      );
    }
  }

  @override
  void dispose() {
    reminders.close();
    links?.cancel();
    super.dispose();
  }

  Future<void> _signOut() async {
    await reminders.close();
    if (androidAlerts) await alerts.cancelAll();
    await FirebaseAuth.instance.signOut();
  }

  Future<void> _createGroup() async {
    final title = await _showTextInputDialog(
      title: 'New group',
      label: 'Group name',
      icon: Icons.groups_rounded,
      validator: (value) {
        if (value.trim().length < 3) {
          return tr(context, 'Use at least 3 characters.');
        }
        return null;
      },
    );

    if (title == null) {
      return;
    }

    await _runConversationAction(() => ChatService.createGroup(title));
  }

  Future<void> _joinByCode() async {
    final code = await _showTextInputDialog(
      title: 'Join group',
      label: 'Invite code',
      icon: Icons.key_rounded,
      textCapitalization: TextCapitalization.characters,
      validator: (value) {
        if (value.trim().length < 6) {
          return tr(context, 'Enter a valid invite code.');
        }
        return null;
      },
    );

    if (code == null) {
      return;
    }

    await _runConversationAction(
      () => ChatService.joinConversationByCode(code),
    );
  }

  Future<void> _startDirectChat() async {
    final email = await _showTextInputDialog(
      title: 'New chat',
      label: 'Email address',
      icon: Icons.alternate_email_rounded,
      keyboardType: TextInputType.emailAddress,
      textCapitalization: TextCapitalization.none,
      validator: (value) {
        final email = value.trim();
        if (email.isEmpty || !email.contains('@')) {
          return tr(context, 'Enter a valid email address.');
        }
        return null;
      },
    );

    if (email == null) {
      return;
    }

    await _runConversationAction(() => ChatService.startDirectChat(email));
  }

  Future<void> _runConversationAction(Future<String> Function() action) async {
    setState(() {
      _isConversationActionRunning = true;
    });

    try {
      final conversationId = await action();

      if (mounted) {
        setState(() {
          tab = 0;
          _selectedConversationId = conversationId;
        });
      }
    } on FirebaseException catch (error) {
      if (mounted) {
        _showError(tr(context, error.message ?? 'Conversation action failed.'));
      }
    } catch (error) {
      _showError('$error'.replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() {
          _isConversationActionRunning = false;
        });
      }
    }
  }

  Future<String?> _showTextInputDialog({
    required String title,
    required String label,
    required IconData icon,
    required String? Function(String value) validator,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.sentences,
  }) async {
    var enteredValue = '';
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<String>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text(tr(context, title)),
          content: Form(
            key: formKey,
            child: TextFormField(
              onChanged: (value) => enteredValue = value,
              autofocus: true,
              keyboardType: keyboardType,
              textCapitalization: textCapitalization,
              decoration: InputDecoration(
                labelText: tr(context, label),
                prefixIcon: Icon(icon),
              ),
              validator: (value) => validator(value ?? ''),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(tr(context, 'Cancel')),
            ),
            FilledButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) {
                  return;
                }
                Navigator.of(ctx).pop(enteredValue.trim());
              },
              child: Text(tr(context, 'Continue')),
            ),
          ],
        );
      },
    );

    return result;
  }

  void _showError(String message) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _syncSelectedConversation(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> conversations,
  ) {
    final selectedId = _selectedConversationId;
    final selectedStillExists =
        selectedId != null && conversations.any((doc) => doc.id == selectedId);

    if (selectedId == null || selectedStillExists) {
      return;
    }

    const String? nextSelection = null;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _selectedConversationId == nextSelection) {
        return;
      }

      setState(() {
        _selectedConversationId = nextSelection;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PopScope(
      canPop: _selectedConversationId == null,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && mounted) setState(() => _selectedConversationId = null);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: _selectedConversationId == null
              ? null
              : BackButton(
                  onPressed: () =>
                      setState(() => _selectedConversationId = null),
                ),
          title: Text(
            tr(context, tabs[tab]),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            const LanguageButton(),
            IconButton(
              tooltip: tr(context, 'Profile'),
              icon: const Icon(Icons.account_circle_outlined),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ProfilePage()),
              ),
            ),
            IconButton(
              tooltip: tr(context, 'Logout'),
              onPressed: _signOut,
              icon: const Icon(Icons.logout_rounded),
            ),
          ],
        ),
        bottomNavigationBar: _selectedConversationId == null
            ? NavigationBar(
                selectedIndex: tab,
                onDestinationSelected: (v) => setState(() => tab = v),
                destinations: [
                  for (final (i, key) in tabs.indexed)
                    NavigationDestination(
                      icon: Icon(
                        [
                          Icons.forum_outlined,
                          Icons.auto_stories_outlined,
                          Icons.calendar_month_outlined,
                          Icons.folder_outlined,
                        ][i],
                      ),
                      label: tr(context, key),
                    ),
                ],
              )
            : null,
        body: DecoratedBox(
          decoration: const BoxDecoration(color: Color(0xFFF5F7FA)),
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _conversations,
            builder: (ctx, snapshot) {
              if (snapshot.hasData) {
                _notifyAboutIncomingMessages(snapshot.data!.docs);
              }
              if (tab == 2) return const CalendarPage();
              if (tab == 3) return const NotesPage();
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      _conversationLoadError(snapshot.error),
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }

              final conversations = [...?snapshot.data?.docs];
              conversations.sort((left, right) {
                final leftTime = _sortTime(left.data());
                final rightTime = _sortTime(right.data());
                return rightTime.compareTo(leftTime);
              });
              _syncSelectedConversation(conversations);
              if (tab == 1) return StoriesPage(conversations);

              final selectedConversation = conversations
                  .where((doc) => doc.id == _selectedConversationId)
                  .firstOrNull;

              return Column(
                children: [
                  if (selectedConversation == null)
                    _ConversationActions(
                      isBusy: _isConversationActionRunning,
                      onNewChat: _startDirectChat,
                      onNewGroup: _createGroup,
                      onJoin: _joinByCode,
                    ),
                  if (selectedConversation == null && conversations.isNotEmpty)
                    Expanded(
                      child: ListView.separated(
                        itemCount: conversations.length,
                        separatorBuilder: (_, __) =>
                            const Divider(height: 1, indent: 72),
                        itemBuilder: (_, index) {
                          final doc = conversations[index];
                          final data = doc.data();
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 6,
                            ),
                            leading: CircleAvatar(
                              child: Icon(
                                data['type'] == 'group'
                                    ? Icons.groups
                                    : Icons.person_outline,
                              ),
                            ),
                            title: Text(
                              _conversationTitle(data),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              (data['lastMessage'] ?? '').toString().isEmpty
                                  ? tr(context, 'No messages yet')
                                  : data['lastMessage'],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => setState(
                              () => _selectedConversationId = doc.id,
                            ),
                          );
                        },
                      ),
                    )
                  else if (selectedConversation == null)
                    Expanded(
                      child: Center(
                        child: Text(
                          tr(context, 'Start a chat or join a group'),
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                    )
                  else ...[
                    InkWell(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => DetailsPage(selectedConversation),
                        ),
                      ),
                      child: _ConversationHeader(
                        conversation: selectedConversation,
                      ),
                    ),
                    Expanded(
                      child: ChatMessages(
                        key: ValueKey(selectedConversation.id),
                        conversationId: selectedConversation.id,
                      ),
                    ),
                    NewMessage(
                      key: ValueKey(selectedConversation.id),
                      conversationId: selectedConversation.id,
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  String _conversationLoadError(Object? error) {
    if (error is FirebaseException) {
      final details = error.message ?? error.code;
      return 'Could not load conversations: $details';
    }

    return 'Could not load conversations. Please try again.';
  }

  int _sortTime(Map<String, dynamic> data) {
    final lastMessageAt = data['lastMessageAt'];
    final updatedAt = data['updatedAt'];
    final createdAt = data['createdAt'];
    final timestamp = lastMessageAt is Timestamp
        ? lastMessageAt
        : updatedAt is Timestamp
        ? updatedAt
        : createdAt is Timestamp
        ? createdAt
        : null;

    return timestamp?.millisecondsSinceEpoch ?? 0;
  }

  void _notifyAboutIncomingMessages(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> conversations,
  ) {
    final user = FirebaseAuth.instance.currentUser!;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }

      String? latestIncomingMessage;

      for (final conversation in conversations) {
        final data = conversation.data();
        final timestamp = _sortTime(data);
        final previousTimestamp = _knownConversationTimes[conversation.id];

        _knownConversationTimes[conversation.id] = timestamp;

        if (!_hasLoadedConversations ||
            previousTimestamp == null ||
            timestamp <= previousTimestamp ||
            data['lastMessageSenderId'] == user.uid) {
          continue;
        }

        final message = '${data['lastMessage'] ?? ''}'.trim();
        if (message.isNotEmpty) {
          latestIncomingMessage = message;
        }
      }

      _hasLoadedConversations = true;

      if (latestIncomingMessage == null) {
        return;
      }

      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${tr(context, "New message")} · $latestIncomingMessage',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    });
  }
}

class _ConversationActions extends StatelessWidget {
  const _ConversationActions({
    required this.isBusy,
    required this.onNewChat,
    required this.onNewGroup,
    required this.onJoin,
  });

  final bool isBusy;
  final VoidCallback onNewChat;
  final VoidCallback onNewGroup;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      color: Theme.of(context).colorScheme.surface,
      child: Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: isBusy ? null : onNewChat,
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: Text(tr(context, 'Chat')),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: isBusy ? null : onNewGroup,
              icon: const Icon(Icons.groups_rounded),
              label: Text(tr(context, 'Group')),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.outlined(
            tooltip: tr(context, 'Join group'),
            onPressed: isBusy ? null : onJoin,
            icon: const Icon(Icons.key_rounded),
          ),
        ],
      ),
    );
  }
}

class _ConversationHeader extends StatelessWidget {
  const _ConversationHeader({required this.conversation});

  final QueryDocumentSnapshot<Map<String, dynamic>> conversation;

  @override
  Widget build(BuildContext context) {
    final data = conversation.data();
    final type = data['type'] ?? 'group';
    final inviteCode = data['inviteCode'] ?? '';
    final title = _conversationTitle(data);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: Colors.black.withAlpha(10)),
          bottom: BorderSide(color: Colors.black.withAlpha(10)),
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: Theme.of(context).colorScheme.primaryContainer,
            child: Icon(
              type == 'direct' ? Icons.person_rounded : Icons.groups_rounded,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
          ),
          if (type == 'group' && inviteCode.isNotEmpty)
            TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: inviteCode));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(tr(context, 'Invite code copied.'))),
                  );
                }
              },
              icon: const Icon(Icons.key_rounded),
              label: Text(inviteCode),
            ),
        ],
      ),
    );
  }
}

String _conversationTitle(Map<String, dynamic> data) {
  final type = data['type'] ?? 'group';

  if (type == 'direct') {
    final user = FirebaseAuth.instance.currentUser!;
    final names = Map<String, dynamic>.from(data['memberNames'] ?? {});
    final otherNames = names.entries
        .where((entry) => entry.key != user.uid)
        .map((entry) => '${entry.value}')
        .where((name) => name.trim().isNotEmpty)
        .toList();

    return otherNames.isEmpty ? 'Direct chat' : otherNames.first;
  }

  final title = '${data['title'] ?? ''}'.trim();
  return title.isEmpty ? 'Group chat' : title;
}
