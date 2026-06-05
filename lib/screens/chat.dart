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

  String? _selectedConversationId;
  var _isConversationActionRunning = false;
  var _hasLoadedConversations = false;

  Future<void> _signOut() async {
    await FirebaseAuth.instance.signOut();
  }

  Future<void> _createGroup() async {
    final title = await _showTextInputDialog(
      title: 'New group',
      label: 'Group name',
      icon: Icons.groups_rounded,
      validator: (value) {
        if (value.trim().length < 3) {
          return 'Use at least 3 characters.';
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
          return 'Enter a valid invite code.';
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
          return 'Enter a valid email address.';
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
          _selectedConversationId = conversationId;
        });
      }
    } on FirebaseException catch (error) {
      _showError(error.message ?? 'Conversation action failed.');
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
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<String>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text(title),
          content: Form(
            key: formKey,
            child: TextFormField(
              controller: controller,
              autofocus: true,
              keyboardType: keyboardType,
              textCapitalization: textCapitalization,
              decoration: InputDecoration(
                labelText: label,
                prefixIcon: Icon(icon),
              ),
              validator: (value) => validator(value ?? ''),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) {
                  return;
                }
                Navigator.of(ctx).pop(controller.text.trim());
              },
              child: const Text('Continue'),
            ),
          ],
        );
      },
    );

    controller.dispose();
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

    if (selectedStillExists) {
      return;
    }

    final nextSelection = conversations.isEmpty ? null : conversations.first.id;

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

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.forum_rounded),
            SizedBox(width: 10),
            Text('FlutterChat'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Logout',
            onPressed: _signOut,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: const BoxDecoration(color: Color(0xFFF5F7FA)),
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: ChatService.conversationsStream(),
          builder: (ctx, snapshot) {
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
            _notifyAboutIncomingMessages(conversations);

            final selectedConversation = conversations
                .where((doc) => doc.id == _selectedConversationId)
                .firstOrNull;

            return Column(
              children: [
                _ConversationActions(
                  isBusy: _isConversationActionRunning,
                  onNewChat: _startDirectChat,
                  onNewGroup: _createGroup,
                  onJoin: _joinByCode,
                ),
                if (conversations.isNotEmpty)
                  _ConversationStrip(
                    conversations: conversations,
                    selectedConversationId: _selectedConversationId,
                    onSelect: (conversationId) {
                      setState(() {
                        _selectedConversationId = conversationId;
                      });
                    },
                  ),
                if (selectedConversation == null)
                  Expanded(
                    child: Center(
                      child: Icon(
                        Icons.chat_bubble_outline_rounded,
                        color: theme.colorScheme.primary,
                        size: 56,
                      ),
                    ),
                  )
                else ...[
                  _ConversationHeader(conversation: selectedConversation),
                  Expanded(
                    child: ChatMessages(
                      conversationId: selectedConversation.id,
                    ),
                  ),
                  NewMessage(conversationId: selectedConversation.id),
                ],
              ],
            );
          },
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
        SnackBar(content: Text('New message: $latestIncomingMessage')),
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
              label: const Text('Chat'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: isBusy ? null : onNewGroup,
              icon: const Icon(Icons.groups_rounded),
              label: const Text('Group'),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.outlined(
            tooltip: 'Join group',
            onPressed: isBusy ? null : onJoin,
            icon: const Icon(Icons.key_rounded),
          ),
        ],
      ),
    );
  }
}

class _ConversationStrip extends StatelessWidget {
  const _ConversationStrip({
    required this.conversations,
    required this.selectedConversationId,
    required this.onSelect,
  });

  final List<QueryDocumentSnapshot<Map<String, dynamic>>> conversations;
  final String? selectedConversationId;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 86,
      padding: const EdgeInsets.only(left: 12, right: 12, bottom: 10),
      color: Theme.of(context).colorScheme.surface,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: conversations.length,
        separatorBuilder: (ctx, index) => const SizedBox(width: 8),
        itemBuilder: (ctx, index) {
          final conversation = conversations[index];
          final data = conversation.data();
          final isSelected = conversation.id == selectedConversationId;
          final title = _conversationTitle(data);
          final lastMessage = (data['lastMessage'] ?? '') as String;

          return InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => onSelect(conversation.id),
            child: Container(
              width: 180,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isSelected
                    ? Theme.of(context).colorScheme.primaryContainer
                    : const Color(0xFFF7FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isSelected
                      ? Theme.of(context).colorScheme.primary
                      : const Color(0xFFE4E9F0),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    lastMessage.isEmpty ? 'No messages yet' : lastMessage,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.black.withAlpha(150),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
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
                    const SnackBar(content: Text('Invite code copied.')),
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
