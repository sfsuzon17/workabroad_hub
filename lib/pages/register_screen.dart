import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/formatters.dart';
import '../widgets/auth_layout.dart';
import 'login_screen.dart';

/// Employee (student) registration. Creates the Firebase Auth account and the
/// `users/{uid}` profile with role `employee` (shown as "Employee").
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    User? user;
    try {
      final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: _email.text.trim(),
        password: _password.text,
      );
      user = cred.user;
      if (user == null) throw const AppException('Account could not be created.');
      final name = _name.text.trim();
      await user.updateDisplayName(name);
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'name': name,
        'email': _email.text.trim(),
        'role': 'employee',
        'createdAt': FieldValue.serverTimestamp(),
      }).timeout(const Duration(seconds: 20));
      // Ask the user to confirm their email address (does not block sign-in).
      try {
        await user.sendEmailVerification();
      } catch (e) {
        debugPrint('Verification email not sent: $e');
      }
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      // Do not leave a half-created account behind.
      if (user != null && e is! FirebaseAuthException) {
        try {
          await user.delete();
        } catch (_) {
          // Best-effort cleanup; the original error is shown below.
        }
      }
      if (mounted) setState(() => _error = friendlyError(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      icon: Icons.school_outlined,
      title: context.tr('Create Employee account'),
      subtitle: context.tr('For international students looking for part-time work.'),
      child: Form(
        key: _form,
        child: AutofillGroup(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SocialSignInButtons(employer: false, onError: (m) => setState(() => _error = m)),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.name],
              validator: (v) => Validators.required(context, v),
              decoration: InputDecoration(labelText: context.tr('Full name'), prefixIcon: const Icon(Icons.person_outline)),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              validator: (v) => Validators.email(context, v),
              decoration: InputDecoration(labelText: context.tr('Email'), prefixIcon: const Icon(Icons.email_outlined)),
            ),
            const SizedBox(height: 14),
            PasswordField(controller: _password, label: context.tr('Password'), validator: (v) => Validators.password(context, v)),
            const SizedBox(height: 14),
            PasswordField(
              controller: _confirm,
              label: context.tr('Confirm password'),
              validator: (v) => v != _password.text ? context.tr('Passwords do not match.') : null,
              onSubmitted: (_) => _register(),
            ),
            const SizedBox(height: 16),
            if (_error != null) ...[
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error, fontWeight: FontWeight.w600)),
              const SizedBox(height: 10),
            ],
            FilledButton(
              onPressed: _busy ? null : _register,
              child: _busy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(context.tr('Create account')),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const LoginScreen())),
              child: Text(context.tr('Already have an account? Log in')),
            ),
          ]),
        ),
      ),
    );
  }
}
