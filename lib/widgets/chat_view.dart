import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_preferences.dart';
import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/session.dart';
import '../models/job_application.dart';
import '../services/hub_firebase_service.dart';
import '../services/translation_service.dart';
import 'common.dart';

/// Opens the conversation for an application: a dialog on wide screens and a
/// full page on phones.
Future<void> showChat(BuildContext context, JobApplication app) {
  HubFirebaseService.instance.markChatRead(app);
  if (Breakpoints.isMobile(context)) {
    return Navigator.of(context).push(MaterialPageRoute(builder: (_) => _ChatPage(app: app)));
  }
  return showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      insetPadding: const EdgeInsets.all(24),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600, maxHeight: 760),
        child: ChatView(app: app, mode: ChatMode.dialog),
      ),
    ),
  );
}

class _ChatPage extends StatelessWidget {
  const _ChatPage({required this.app});
  final JobApplication app;

  @override
  Widget build(BuildContext context) => Scaffold(body: SafeArea(child: ChatView(app: app, mode: ChatMode.page)));
}

/// dialog: close button · page: back button · pane: no button (Messages page).
enum ChatMode { dialog, page, pane }

/// Language that translations go into, shared by all chats in this session.
/// Defaults to the app language.
final ValueNotifier<String?> chatTranslateTarget = ValueNotifier<String?>(null);

/// Whether incoming messages are translated automatically.
final ValueNotifier<bool> chatAutoTranslate = ValueNotifier<bool>(false);

String _defaultTarget() => AppPreferences.instance.isKorean ? 'Korean' : 'English';

class ChatView extends StatefulWidget {
  const ChatView({super.key, required this.app, this.mode = ChatMode.dialog});
  final JobApplication app;
  final ChatMode mode;

  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> {
  late final Stream<List<Map<String, dynamic>>> _stream = HubFirebaseService.instance.messages(widget.app.id);
  late final Stream<JobApplication?> _appStream = HubFirebaseService.instance.applicationStream(widget.app.id);
  final _input = TextEditingController();
  final _scroll = ScrollController();
  bool _sending = false;
  bool _translatingDraft = false;
  int _lastCount = 0;

  /// messageId -> translated text (shown under the bubble).
  final Map<String, String> _translations = {};
  final Set<String> _translating = {};

  String get _target => chatTranslateTarget.value ?? _defaultTarget();

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send(JobApplication app) async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await HubFirebaseService.instance.sendMessage(app, text);
      _input.clear();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _translateMessage(Map<String, dynamic> m) async {
    final id = m['id'].toString();
    final text = (m['text'] ?? '').toString();
    if (text.isEmpty || _translating.contains(id)) return;
    setState(() => _translating.add(id));
    try {
      final out = await TranslationService.instance.translate(text, _target);
      if (mounted) setState(() => _translations[id] = out);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _translating.remove(id));
    }
  }

  Future<void> _translateDraft() async {
    final text = _input.text.trim();
    if (text.isEmpty || _translatingDraft) return;
    final language = await _pickLanguage(context.tr('Translate my message into'));
    if (language == null || !mounted) return;
    setState(() => _translatingDraft = true);
    try {
      final out = await TranslationService.instance.translate(text, language);
      if (!mounted) return;
      _input.text = out;
      _input.selection = TextSelection.collapsed(offset: out.length);
      showSnack(context, context.tr('Translated. Check the text, then press Send.'));
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _translatingDraft = false);
    }
  }

  Future<String?> _pickLanguage(String title) {
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(title),
        children: [
          for (final e in kTranslationLanguages.entries)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, e.key),
              child: Row(children: [
                Icon(e.key == _target ? Icons.radio_button_checked : Icons.radio_button_unchecked, size: 18),
                const SizedBox(width: 10),
                Text(e.value),
              ]),
            ),
        ],
      ),
    );
  }

  Future<void> _delete(JobApplication app, Map<String, dynamic> m, {required bool everyone, required bool wasLast}) async {
    final ok = await confirmDialog(
      context,
      title: context.tr(everyone ? 'Delete for everyone?' : 'Delete for me?'),
      message: context.tr(everyone
          ? 'The message will be replaced with "This message was deleted" for both of you.'
          : 'The message will be hidden only for you. The other person can still see it.'),
      confirmLabel: context.tr('Delete'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      final s = HubFirebaseService.instance;
      if (everyone) {
        await s.deleteMessageForEveryone(app, m['id'].toString(), wasLast: wasLast);
      } else {
        await s.deleteMessageForMe(app.id, m['id'].toString());
      }
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(context, e), error: true);
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<JobApplication?>(
      stream: _appStream,
      builder: (context, appSnap) {
        final app = appSnap.data ?? widget.app;
        return ListenableBuilder(
          listenable: Listenable.merge([chatTranslateTarget, chatAutoTranslate]),
          builder: (context, _) => _build(context, app),
        );
      },
    );
  }

  Widget _build(BuildContext context, JobApplication app) {
    final me = Session.instance.uid;
    final iAmStudent = me == app.studentId;
    final otherName = iAmStudent
        ? (app.companyName.isEmpty ? context.tr('Employer') : app.companyName)
        : (app.studentName.isEmpty ? context.tr('Applicant') : app.studentName);
    final otherRead = app.otherReadAt(me);
    final otherDelivered = app.otherDeliveredAt(me);

    return Column(children: [
      Container(
        decoration: const BoxDecoration(gradient: Palette.brand),
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
        child: Row(children: [
          if (widget.mode != ChatMode.pane)
            IconButton(
              tooltip: context.tr('Close'),
              onPressed: () => Navigator.pop(context),
              icon: Icon(widget.mode == ChatMode.dialog ? Icons.close : Icons.arrow_back, color: Colors.white),
            )
          else
            const SizedBox(width: 8),
          UserAvatar(url: iAmStudent ? '' : app.studentPhotoUrl, name: otherName, radius: 18, icon: iAmStudent ? Icons.storefront : Icons.person),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(otherName, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
              Text(app.jobTitle, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ]),
          ),
          // AI translation controls.
          Tooltip(
            message: context.tr('Translate incoming messages automatically'),
            child: FilterChip(
              avatar: Icon(Icons.translate, size: 16, color: chatAutoTranslate.value ? Palette.indigo : Colors.white),
              label: Text(kTranslationLanguages[_target] ?? _target,
                  style: TextStyle(color: chatAutoTranslate.value ? Palette.indigo : Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
              selected: chatAutoTranslate.value,
              showCheckmark: false,
              selectedColor: Colors.white,
              backgroundColor: Colors.white.withValues(alpha: 0.15),
              side: const BorderSide(color: Colors.white54),
              onSelected: (v) => chatAutoTranslate.value = v,
            ),
          ),
          IconButton(
            tooltip: context.tr('Translation language'),
            onPressed: () async {
              final l = await _pickLanguage(context.tr('Translate messages into'));
              if (l != null) {
                chatTranslateTarget.value = l;
                _translations.clear();
              }
            },
            icon: const Icon(Icons.language, color: Colors.white),
          ),
        ]),
      ),
      Expanded(
        child: StreamBuilder<List<Map<String, dynamic>>>(
          stream: _stream,
          builder: (context, snap) {
            if (snap.hasError) return ErrorState(error: snap.error!);
            if (!snap.hasData) return const LoadingState();
            final all = snap.data!;
            final messages = all.where((m) => !((m['deletedFor'] as List?) ?? const []).contains(me)).toList();
            if (all.length != _lastCount) {
              _lastCount = all.length;
              _scrollToEnd();
              if (all.isNotEmpty && all.last['senderId'] != me) {
                HubFirebaseService.instance.markChatRead(app, force: true);
              }
            }
            if (messages.isEmpty) {
              return EmptyState(
                icon: Icons.forum_outlined,
                title: context.tr('No messages yet'),
                message: context.tr('Say hello or ask a question about the job.'),
              );
            }
            return ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.all(14),
              itemCount: messages.length,
              itemBuilder: (context, i) {
                final m = messages[i];
                final mine = m['senderId'] == me;
                final deleted = m['deletedForEveryone'] == true;
                final id = m['id'].toString();
                final time = parseDate(m['createdAt']);
                final text = (m['text'] ?? '').toString();
                if (!mine && !deleted && chatAutoTranslate.value && !_translations.containsKey(id) && !_translating.contains(id)) {
                  final cached = TranslationService.instance.cached(text, _target);
                  if (cached != null) {
                    _translations[id] = cached;
                  } else {
                    WidgetsBinding.instance.addPostFrameCallback((_) => _translateMessage(m));
                  }
                }
                return _Bubble(
                  key: ValueKey(id),
                  mine: mine,
                  deleted: deleted,
                  text: text,
                  time: time,
                  status: !mine
                      ? null
                      : m['pending'] == true || time == null
                          ? _Tick.pending
                          : (otherRead != null && !otherRead.isBefore(time))
                              ? _Tick.seen
                              : (otherDelivered != null && !otherDelivered.isBefore(time))
                                  ? _Tick.delivered
                                  : _Tick.sent,
                  translation: _translations[id],
                  translating: _translating.contains(id),
                  onAction: (action) {
                    switch (action) {
                      case 'copy':
                        Clipboard.setData(ClipboardData(text: text));
                        showSnack(context, context.tr('Copied.'));
                      case 'translate':
                        _translateMessage(m);
                      case 'deleteMe':
                        _delete(app, m, everyone: false, wasLast: false);
                      case 'deleteAll':
                        _delete(app, m, everyone: true, wasLast: i == messages.length - 1);
                    }
                  },
                );
              },
            );
          },
        ),
      ),
      const Divider(height: 1),
      if (app.isWithdrawn)
        Padding(
          padding: const EdgeInsets.all(14),
          child: Text(context.tr('This application was withdrawn, so the conversation is closed.'), style: TextStyle(color: context.appColors.muted)),
        )
      else
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
          child: Row(children: [
            IconButton(
              tooltip: context.tr('Translate my message'),
              onPressed: _translatingDraft ? null : _translateDraft,
              icon: _translatingDraft
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.g_translate),
            ),
            Expanded(
              child: TextField(
                controller: _input,
                minLines: 1,
                maxLines: 4,
                maxLength: 2000,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(app),
                decoration: InputDecoration(hintText: context.tr('Write a message…'), counterText: ''),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: context.tr('Send'),
              onPressed: _sending ? null : () => _send(app),
              icon: _sending
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.send_rounded),
            ),
          ]),
        ),
    ]);
  }
}

enum _Tick { pending, sent, delivered, seen }

class _Bubble extends StatelessWidget {
  const _Bubble({
    super.key,
    required this.mine,
    required this.deleted,
    required this.text,
    required this.time,
    required this.status,
    required this.translation,
    required this.translating,
    required this.onAction,
  });

  final bool mine;
  final bool deleted;
  final String text;
  final DateTime? time;
  final _Tick? status;
  final String? translation;
  final bool translating;
  final ValueChanged<String> onAction;

  @override
  Widget build(BuildContext context) {
    final fg = mine ? Colors.white : null;
    final muted = mine ? Colors.white70 : context.appColors.muted;

    Widget tick() {
      switch (status) {
        case _Tick.pending:
          return Tooltip(message: context.tr('Sending…'), child: Icon(Icons.schedule, size: 14, color: muted));
        case _Tick.sent:
          return Tooltip(message: context.tr('Sent'), child: Icon(Icons.done, size: 15, color: muted));
        case _Tick.delivered:
          return Tooltip(message: context.tr('Delivered'), child: Icon(Icons.done_all, size: 15, color: muted));
        case _Tick.seen:
          return Tooltip(message: context.tr('Seen'), child: const Icon(Icons.done_all, size: 15, color: Color(0xFF7DF9FF)));
        case null:
          return const SizedBox.shrink();
      }
    }

    final bubble = Container(
      constraints: const BoxConstraints(maxWidth: 400),
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.fromLTRB(14, 9, 6, 7),
      decoration: BoxDecoration(
        gradient: mine && !deleted ? Palette.brand : null,
        color: deleted ? context.appColors.border : (mine ? null : context.appColors.softBlue),
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(16),
          topRight: const Radius.circular(16),
          bottomLeft: Radius.circular(mine ? 16 : 4),
          bottomRight: Radius.circular(mine ? 4 : 16),
        ),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Flexible(
          child: Column(crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
            if (deleted)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.block, size: 14, color: context.appColors.muted),
                const SizedBox(width: 4),
                Text(context.tr('This message was deleted'),
                    style: TextStyle(fontStyle: FontStyle.italic, color: context.appColors.muted)),
              ])
            else
              SelectableText(text, style: TextStyle(color: fg, height: 1.35)),
            if (!deleted && (translation != null || translating)) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                decoration: BoxDecoration(
                  color: (mine ? Colors.white : Palette.indigo).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: translating && translation == null
                    ? Row(mainAxisSize: MainAxisSize.min, children: [
                        SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.6, color: muted)),
                        const SizedBox(width: 6),
                        Text(context.tr('Translating…'), style: TextStyle(fontSize: 12, color: muted)),
                      ])
                    : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.auto_awesome, size: 12, color: muted),
                          const SizedBox(width: 4),
                          Text(context.tr('AI translation'), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: muted)),
                        ]),
                        const SizedBox(height: 2),
                        SelectableText(translation!, style: TextStyle(color: fg, height: 1.35)),
                      ]),
              ),
            ],
            const SizedBox(height: 3),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Text(time == null ? context.tr('Sending…') : formatDateTime(time), style: TextStyle(fontSize: 10.5, color: muted)),
              if (status != null) ...[const SizedBox(width: 4), tick()],
            ]),
          ]),
        ),
        SizedBox(
          width: 28,
          height: 28,
          child: PopupMenuButton<String>(
            padding: EdgeInsets.zero,
            iconSize: 18,
            tooltip: context.tr('Message options'),
            icon: Icon(Icons.more_vert, color: muted),
            onSelected: onAction,
            itemBuilder: (_) => [
              if (!deleted) PopupMenuItem(value: 'copy', child: _MenuRow(Icons.copy, context.tr('Copy'))),
              if (!deleted) PopupMenuItem(value: 'translate', child: _MenuRow(Icons.translate, context.tr('Translate'))),
              PopupMenuItem(value: 'deleteMe', child: _MenuRow(Icons.delete_outline, context.tr('Delete for me'))),
              if (mine && !deleted)
                PopupMenuItem(value: 'deleteAll', child: _MenuRow(Icons.delete_forever_outlined, context.tr('Delete for everyone'), danger: true)),
            ],
          ),
        ),
      ]),
    );

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.85, end: 1),
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutBack,
        builder: (context, v, child) => Transform.scale(scale: v, alignment: mine ? Alignment.centerRight : Alignment.centerLeft, child: child),
        child: bubble,
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow(this.icon, this.label, {this.danger = false});
  final IconData icon;
  final String label;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? context.colors.error : null;
    return Row(children: [
      Icon(icon, size: 18, color: color),
      const SizedBox(width: 10),
      Text(label, style: TextStyle(color: color)),
    ]);
  }
}

/// Chat button with an unread dot.
class ChatButton extends StatelessWidget {
  const ChatButton({super.key, required this.app, this.label = true});
  final JobApplication app;
  final bool label;

  @override
  Widget build(BuildContext context) {
    final unread = app.hasUnreadFor(Session.instance.uid);
    final icon = Badge(isLabelVisible: unread, smallSize: 9, child: const Icon(Icons.chat_bubble_outline, size: 18));
    if (!label) {
      return IconButton(tooltip: context.tr('Messages'), onPressed: () => showChat(context, app), icon: icon);
    }
    return OutlinedButton.icon(
      onPressed: () => showChat(context, app),
      icon: icon,
      label: Text(context.tr(unread ? 'New message' : 'Messages')),
    );
  }
}
