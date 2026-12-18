import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/session.dart';
import '../services/support_service.dart';
import 'auth_layout.dart';
import 'common.dart';

/// Floating "Contact us" button. Signed-in users get a two-way chat with the
/// site team; visitors get a short form. Hidden for the site owner.
class ContactUsFab extends StatelessWidget {
  const ContactUsFab({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Session.instance,
      builder: (context, _) {
        final s = Session.instance;
        if (s.isOwner) return const SizedBox.shrink();
        Widget fab(bool unread) => FloatingActionButton.extended(
              heroTag: 'contact-us',
              onPressed: () => showSupportChat(context),
              backgroundColor: Palette.indigo,
              foregroundColor: Colors.white,
              icon: Badge(isLabelVisible: unread, smallSize: 10, child: const Icon(Icons.support_agent)),
              label: Text(context.tr('Contact us')),
            );
        if (!s.isSignedIn) return fab(false);
        return StreamBuilder<Map<String, dynamic>?>(
          stream: SupportService.instance.thread(s.uid),
          builder: (context, snap) => fab(SupportService.unreadFor(snap.data, owner: false)),
        );
      },
    );
  }
}

/// Opens the contact panel: bottom-right card on wide screens, full page on
/// phones.
Future<void> showSupportChat(BuildContext context) {
  final s = Session.instance;
  final Widget body = s.isSignedIn ? SupportChatPanel(threadUid: s.uid, asOwner: false, showClose: true) : const _VisitorForm();
  if (Breakpoints.isMobile(context)) {
    return Navigator.of(context).push(MaterialPageRoute(builder: (_) => Scaffold(body: SafeArea(child: body))));
  }
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black26,
    builder: (_) => Align(
      alignment: Alignment.bottomRight,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Material(
          elevation: 12,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(width: 400, height: 580, child: body),
        ),
      ),
    ),
  );
}

Widget _header(BuildContext context, {required String title, required String subtitle, required bool showClose}) {
  return Container(
    decoration: const BoxDecoration(gradient: Palette.brand),
    padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
    child: Row(children: [
      const CircleAvatar(backgroundColor: Colors.white24, foregroundColor: Colors.white, child: Icon(Icons.support_agent)),
      const SizedBox(width: 10),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
          Text(subtitle, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ]),
      ),
      if (showClose)
        IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, color: Colors.white), tooltip: context.tr('Close')),
    ]),
  );
}

/// Two-way support conversation. Used by users (their own thread) and by the
/// site owner in the Admin panel ([asOwner] = true).
class SupportChatPanel extends StatefulWidget {
  const SupportChatPanel({super.key, required this.threadUid, required this.asOwner, this.showClose = false, this.title});
  final String threadUid;
  final bool asOwner;
  final bool showClose;
  final String? title;

  @override
  State<SupportChatPanel> createState() => _SupportChatPanelState();
}

class _SupportChatPanelState extends State<SupportChatPanel> {
  late final Stream<List<Map<String, dynamic>>> _messages = SupportService.instance.threadMessages(widget.threadUid);
  late final Stream<Map<String, dynamic>?> _thread = SupportService.instance.thread(widget.threadUid);
  final _input = TextEditingController();
  final _scroll = ScrollController();
  bool _sending = false;
  int _count = 0;

  @override
  void initState() {
    super.initState();
    SupportService.instance.markRead(widget.threadUid, asOwner: widget.asOwner);
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await SupportService.instance.send(widget.threadUid, text, fromOwner: widget.asOwner);
      _input.clear();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      _header(
        context,
        title: widget.title ?? context.tr('WorkAbroad Hub support'),
        subtitle: widget.asOwner ? context.tr('You are replying as the site team.') : context.tr('We usually reply within one day.'),
        showClose: widget.showClose,
      ),
      Expanded(
        child: StreamBuilder<Map<String, dynamic>?>(
          stream: _thread,
          builder: (context, threadSnap) => StreamBuilder<List<Map<String, dynamic>>>(
            stream: _messages,
            builder: (context, snap) {
              if (snap.hasError) return ErrorState(error: snap.error!);
              if (!snap.hasData) return const LoadingState();
              final messages = snap.data!;
              if (messages.length != _count) {
                _count = messages.length;
                SupportService.instance.markRead(widget.threadUid, asOwner: widget.asOwner);
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
                });
              }
              if (messages.isEmpty) {
                return EmptyState(
                  icon: Icons.waving_hand_outlined,
                  title: context.tr('How can we help?'),
                  message: context.tr('Ask about jobs, your account, visas or anything else. The WorkAbroad Hub team will reply here.'),
                );
              }
              final otherRead = parseDate(threadSnap.data?[widget.asOwner ? 'userReadAt' : 'ownerReadAt']);
              return ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.all(12),
                itemCount: messages.length,
                itemBuilder: (context, i) {
                  final m = messages[i];
                  final mine = (m['fromOwner'] == true) == widget.asOwner;
                  final time = parseDate(m['createdAt']);
                  final seen = mine && time != null && otherRead != null && !otherRead.isBefore(time);
                  return Align(
                    alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 300),
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        gradient: mine ? Palette.brand : null,
                        color: mine ? null : context.appColors.softBlue,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
                        SelectableText((m['text'] ?? '').toString(), style: TextStyle(color: mine ? Colors.white : null, height: 1.35)),
                        const SizedBox(height: 2),
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          Text(m['pending'] == true || time == null ? context.tr('Sending…') : formatDateTime(time),
                              style: TextStyle(fontSize: 10.5, color: mine ? Colors.white70 : context.appColors.muted)),
                          if (mine && time != null) ...[
                            const SizedBox(width: 4),
                            Icon(seen ? Icons.done_all : Icons.done, size: 14, color: seen ? const Color(0xFF7DF9FF) : Colors.white70),
                          ],
                        ]),
                      ]),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
      const Divider(height: 1),
      Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 8, 10),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _input,
              minLines: 1,
              maxLines: 4,
              maxLength: 2000,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              decoration: InputDecoration(hintText: context.tr('Write a message…'), counterText: '', isDense: true),
            ),
          ),
          const SizedBox(width: 6),
          IconButton.filled(
            tooltip: context.tr('Send'),
            onPressed: _sending ? null : _send,
            icon: _sending
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.send_rounded),
          ),
        ]),
      ),
    ]);
  }
}

/// Contact form for visitors who are not signed in.
class _VisitorForm extends StatefulWidget {
  const _VisitorForm();

  @override
  State<_VisitorForm> createState() => _VisitorFormState();
}

class _VisitorFormState extends State<_VisitorForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _message = TextEditingController();
  bool _sending = false;
  bool _sent = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_sending || !(_form.currentState?.validate() ?? false)) return;
    setState(() => _sending = true);
    try {
      await SupportService.instance.submitContactForm(name: _name.text, email: _email.text, message: _message.text);
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      _header(context, title: context.tr('Contact us'), subtitle: context.tr('We will reply to your email.'), showClose: true),
      Expanded(
        child: _sent
            ? EmptyState(
                icon: Icons.mark_email_read_outlined,
                title: context.tr('Message sent!'),
                message: context.tr('Thank you. We will reply to {email} soon. Log in to chat with us directly next time.', {'email': _email.text.trim()}),
                action: FilledButton(onPressed: () => Navigator.pop(context), child: Text(context.tr('Close'))),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _form,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(context.tr('Leave us a message, or log in to chat with us live.'), style: TextStyle(color: context.appColors.muted)),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _name,
                      maxLength: 100,
                      validator: (v) => Validators.required(context, v),
                      decoration: InputDecoration(labelText: context.tr('Your name'), counterText: ''),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      validator: (v) => Validators.email(context, v),
                      decoration: InputDecoration(labelText: context.tr('Email')),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _message,
                      maxLines: 5,
                      maxLength: 2000,
                      validator: (v) => Validators.required(context, v),
                      decoration: InputDecoration(labelText: context.tr('Message'), alignLabelWithHint: true),
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: _sending ? null : _submit,
                      icon: _sending
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.send_rounded),
                      label: Text(context.tr('Send message')),
                    ),
                  ]),
                ),
              ),
      ),
    ]);
  }
}
