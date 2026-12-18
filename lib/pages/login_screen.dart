import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/formatters.dart';
import '../core/session.dart';
import '../services/hub_firebase_service.dart';
import '../widgets/auth_layout.dart';
import '../widgets/common.dart';
import 'employer_register_screen.dart';
import 'register_screen.dart';

/// Email/password login for Employee (student) or Employer accounts.
/// The account's stored role must match the chosen type.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.employer = false});
  final bool employer;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _email.text.trim(),
        password: _password.text,
      );
      final uid = cred.user!.uid;
      final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
      final role = (doc.data()?['role'] ?? '').toString();
      final isEmployer = role == 'employer';
      final isStudent = role == 'student' || role == 'employee';
      if (widget.employer ? !isEmployer : !isStudent) {
        await Session.instance.signOut();
        throw AppException(widget.employer
            ? 'This account is not an employer account. Please use Employee login.'
            : 'This account is an employer account. Please use Employer login.');
      }
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgotPassword() async {
    final controller = TextEditingController(text: _email.text.trim());
    final formKey = GlobalKey<FormState>();
    final send = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr('Reset password')),
        content: Form(
          key: formKey,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(context.tr('We will email you a link to reset your password.')),
            const SizedBox(height: 14),
            TextFormField(
              controller: controller,
              keyboardType: TextInputType.emailAddress,
              validator: (v) => Validators.email(context, v),
              decoration: InputDecoration(labelText: context.tr('Email'), prefixIcon: const Icon(Icons.email_outlined)),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(context.tr('Cancel'))),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) Navigator.pop(dialogContext, true);
            },
            child: Text(context.tr('Send link')),
          ),
        ],
      ),
    );
    final email = controller.text.trim();
    controller.dispose();
    if (send != true || !mounted) return;
    try {
      await HubFirebaseService.instance.sendPasswordReset(email);
      if (mounted) showSnack(context, context.tr('If an account exists for {email}, a reset link has been sent.', {'email': email}));
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(context, e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final employer = widget.employer;
    return AuthLayout(
      icon: employer ? Icons.business_center_outlined : Icons.school_outlined,
      title: context.tr(employer ? 'Employer Login' : 'Employee Login'),
      subtitle: context.tr(employer ? 'Manage your jobs and applicants.' : 'Find jobs and track your applications.'),
      child: Form(
        key: _form,
        child: AutofillGroup(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SocialSignInButtons(employer: employer, onError: (m) => setState(() => _error = m)),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              validator: (v) => Validators.email(context, v),
              decoration: InputDecoration(labelText: context.tr('Email'), prefixIcon: const Icon(Icons.email_outlined)),
            ),
            const SizedBox(height: 14),
            PasswordField(
              controller: _password,
              label: context.tr('Password'),
              validator: (v) => Validators.required(context, v),
              onSubmitted: (_) => _login(),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: _busy ? null : _forgotPassword, child: Text(context.tr('Forgot password?'))),
            ),
            if (_error != null) ...[
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error, fontWeight: FontWeight.w600)),
              const SizedBox(height: 10),
            ],
            FilledButton(
              onPressed: _busy ? null : _login,
              child: _busy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(context.tr('Log In')),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => Navigator.of(context).pushReplacement(MaterialPageRoute(
                      builder: (_) => employer ? const EmployerRegisterScreen() : const RegisterScreen())),
              child: Text(context.tr("Don't have an account? Sign up")),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => LoginScreen(employer: !employer))),
              child: Text(context.tr(employer ? 'Looking for work? Employee login' : 'Hiring? Employer login')),
            ),
          ]),
        ),
      ),
    );
  }
}
