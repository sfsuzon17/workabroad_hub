import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/session.dart';

// ------------------------------------------------------------- Layout

class Breakpoints {
  Breakpoints._();
  static const mobile = 700.0;
  static const desktop = 1100.0;

  static bool isMobile(BuildContext context) => MediaQuery.sizeOf(context).width < mobile;
  static bool isDesktop(BuildContext context) => MediaQuery.sizeOf(context).width >= desktop;
}

/// Centres content and limits its width on large screens.
class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child, this.maxWidth = 1200, this.padding});
  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final horizontal = Breakpoints.isMobile(context) ? 16.0 : 28.0;
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(padding: padding ?? EdgeInsets.symmetric(horizontal: horizontal), child: child),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.subtitle, this.trailing});
  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final head = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => Container(
          width: 56 * v,
          height: 4,
          decoration: BoxDecoration(gradient: Palette.warm, borderRadius: BorderRadius.circular(4)),
        ),
      ),
      if (subtitle != null) ...[
        const SizedBox(height: 4),
        Text(subtitle!, style: context.text.bodyMedium?.copyWith(color: context.appColors.muted)),
      ],
    ]);
    if (trailing == null) return head;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 12,
      runSpacing: 12,
      children: [head, trailing!],
    );
  }
}

// -------------------------------------------------------------- States

class LoadingState extends StatelessWidget {
  const LoadingState({super.key, this.message});
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const CircularProgressIndicator(),
          if (message != null) ...[const SizedBox(height: 12), Text(message!)],
        ]),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action});
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: const BoxDecoration(gradient: Palette.brand, shape: BoxShape.circle),
              child: Icon(icon, size: 34, color: Colors.white),
            ),
            const SizedBox(height: 14),
            Text(title, textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(message!, textAlign: TextAlign.center, style: TextStyle(color: context.appColors.muted)),
            ],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ]),
        ),
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.error, this.onRetry});
  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    debugPrint('ErrorState: $error');
    return EmptyState(
      icon: Icons.cloud_off_outlined,
      title: context.tr('Could not load data'),
      message: friendlyError(context, error),
      action: onRetry == null ? null : OutlinedButton(onPressed: onRetry, child: Text(context.tr('Try again'))),
    );
  }
}

// ------------------------------------------------------------- Status

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key, this.dense = false});
  final String status;
  final bool dense;

  static Color colorFor(BuildContext context, String status) {
    final c = context.appColors;
    switch (status.toLowerCase()) {
      case 'accepted':
      case 'active':
        return c.success;
      case 'shortlisted':
      case 'under review':
        return c.info;
      case 'pending':
      case 'paused':
        return c.warning;
      case 'rejected':
      case 'closed':
      case 'expired':
        return c.danger;
      default:
        return c.muted;
    }
  }

  static String labelFor(BuildContext context, String status) {
    switch (status.toLowerCase()) {
      case 'active':
      case 'published':
        return context.tr('Active');
      case 'paused':
        return context.tr('Paused');
      case 'closed':
        return context.tr('Closed');
      case 'expired':
        return context.tr('Expired');
      default:
        return context.tr(status);
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = colorFor(context, status);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? 8 : 10, vertical: dense ? 3 : 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        labelFor(context, status),
        style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: dense ? 11 : 12),
      ),
    );
  }
}

// ------------------------------------------------------------- Avatar

final Map<String, MemoryImage> _dataImages = {};

/// Image provider for a stored photo/logo URL. Supports normal web URLs and
/// the `data:` URLs used while Firebase Storage is not enabled. Decoded data
/// images are cached so they are not decoded again on every rebuild.
ImageProvider? imageProviderFor(String url) {
  final u = url.trim();
  if (u.isEmpty) return null;
  if (u.startsWith('data:')) {
    final cached = _dataImages[u];
    if (cached != null) return cached;
    try {
      final image = MemoryImage(base64Decode(u.substring(u.indexOf(',') + 1)));
      if (_dataImages.length > 300) _dataImages.clear();
      _dataImages[u] = image;
      return image;
    } catch (_) {
      return null;
    }
  }
  return NetworkImage(u);
}


class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.url, required this.name, this.radius = 20, this.icon = Icons.person});
  final String url;
  final String name;
  final double radius;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final initials = name.trim().isEmpty
        ? ''
        : name.trim().split(RegExp(r'\s+')).take(2).map((p) => p.characters.first.toUpperCase()).join();
    final provider = imageProviderFor(url);
    return CircleAvatar(
      radius: radius,
      backgroundColor: context.appColors.softBlue,
      foregroundImage: provider,
      onForegroundImageError: provider == null ? null : (error, stack) {},
      child: initials.isEmpty
          ? Icon(icon, size: radius, color: context.colors.primary)
          : Text(initials, style: TextStyle(fontSize: radius * 0.7, fontWeight: FontWeight.w800, color: context.colors.primary)),
    );
  }
}

// ---------------------------------------------------------- Animation

/// Fades and slides its child in once when first built.
class FadeSlideIn extends StatelessWidget {
  const FadeSlideIn({super.key, required this.child, this.delay = 0, this.offset = 16});
  final Widget child;

  /// Extra delay in milliseconds, used to stagger lists.
  final int delay;
  final double offset;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) return child;
    final d = delay < 0 ? 0 : (delay > 600 ? 600 : delay);
    final total = 380 + d;
    final start = d / total;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, t, child) {
        final raw = t <= start ? 0.0 : (t - start) / (1 - start);
        final v = raw > 1.0 ? 1.0 : raw;
        return Opacity(opacity: v, child: Transform.translate(offset: Offset(0, offset * (1 - v)), child: child));
      },
    );
  }
}

/// Card that lifts slightly on hover.
class HoverCard extends StatefulWidget {
  const HoverCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(16)});
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  State<HoverCard> createState() => _HoverCardState();
}

class _HoverCardState extends State<HoverCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: widget.onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(0, _hover ? -3 : 0, 0),
        decoration: BoxDecoration(
          color: context.colors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _hover ? context.colors.primary.withValues(alpha: 0.5) : colors.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: _hover ? 0.10 : 0.04),
              blurRadius: _hover ? 18 : 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: widget.onTap,
            child: Padding(padding: widget.padding, child: widget.child),
          ),
        ),
      ),
    );
  }
}

/// Animated number used by dashboard statistics.
class CountUpText extends StatelessWidget {
  const CountUpText(this.value, {super.key, this.style});
  final int value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text(formatNumber(v.round()), style: style),
    );
  }
}

// ------------------------------------------------------------ Helpers

void showSnack(BuildContext context, String message, {bool error = false}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: error ? context.colors.error : null,
    ));
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(context.tr('Cancel'))),
        FilledButton(
          style: destructive ? FilledButton.styleFrom(backgroundColor: context.colors.error, foregroundColor: context.colors.onError) : null,
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Opens a web link, `mailto:` or file URL. Shows a message if it fails.
Future<void> openLink(BuildContext context, String url) async {
  final uri = Uri.tryParse(url.trim());
  var ok = false;
  if (uri != null && url.trim().isNotEmpty) {
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      ok = false;
    }
  }
  if (!ok && context.mounted) {
    await Clipboard.setData(ClipboardData(text: url));
    if (context.mounted) showSnack(context, context.tr('Could not open the link. It was copied to the clipboard.'));
  }
}

/// Signs out after confirmation and returns to the public homepage.
Future<void> confirmAndSignOut(BuildContext context) async {
  final ok = await confirmDialog(
    context,
    title: context.tr('Log out?'),
    message: context.tr('You will need to log in again to use your account.'),
    confirmLabel: context.tr('Log Out'),
  );
  if (!ok || !context.mounted) return;
  Navigator.of(context).popUntil((route) => route.isFirst);
  await Session.instance.signOut();
}

/// Shows [child] only to signed-in users with the required role. Anyone else
/// (signed out, or the other role) sees a message and a way back home. This
/// is a UI guard; Firestore rules enforce the same access on the server.
class RoleGuard extends StatelessWidget {
  const RoleGuard({super.key, required this.employer, required this.child});
  final bool employer;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Session.instance,
      builder: (context, _) {
        final s = Session.instance;
        if (s.loading) return const Scaffold(body: LoadingState());
        final allowed = s.isSignedIn && (employer ? s.isEmployer : s.isStudent);
        if (allowed) return child;
        return Scaffold(
          appBar: AppBar(),
          body: EmptyState(
            icon: Icons.lock_outline,
            title: context.tr(s.isSignedIn ? 'This page is not available for your account type.' : 'Please log in to continue.'),
            action: FilledButton(
              onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
              child: Text(context.tr('Back to Home')),
            ),
          ),
        );
      },
    );
  }
}

/// Small "label: value" block used on detail views.
class InfoTile extends StatelessWidget {
  const InfoTile({super.key, required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, size: 18, color: context.colors.primary),
      const SizedBox(width: 8),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontSize: 12, color: context.appColors.muted)),
          const SizedBox(height: 2),
          Text(value.isEmpty ? '-' : value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ]),
      ),
    ]);
  }
}
