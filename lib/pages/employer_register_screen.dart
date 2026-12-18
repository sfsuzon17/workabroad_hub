import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/formatters.dart';
import '../widgets/auth_layout.dart';
import 'login_screen.dart';

/// Employer registration. Writes `users/{uid}` (role `employer`) and
/// `employers/{uid}` in one batch.
class EmployerRegisterScreen extends StatefulWidget {
  const EmployerRegisterScreen({super.key});

  @override
  State<EmployerRegisterScreen> createState() => _EmployerRegisterScreenState();
}

class _EmployerRegisterScreenState extends State<EmployerRegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _company = TextEditingController();
  final _contact = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_company, _contact, _phone, _email, _password, _confirm]) {
      c.dispose();
    }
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
      await user.updateDisplayName(_company.text.trim());
      final data = <String, dynamic>{
        'uid': user.uid,
        'companyName': _company.text.trim(),
        'name': _company.text.trim(),
        'contactPerson': _contact.text.trim(),
        'email': _email.text.trim(),
        'phone': _phone.text.trim(),
        'role': 'employer',
        'createdAt': FieldValue.serverTimestamp(),
      };
      final db = FirebaseFirestore.instance;
      final batch = db.batch()
        ..set(db.collection('users').doc(user.uid), data)
        ..set(db.collection('employers').doc(user.uid), data);
      await batch.commit().timeout(const Duration(seconds: 20));
      try {
        await user.sendEmailVerification();
      } catch (e) {
        debugPrint('Verification email not sent: $e');
      }
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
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
    Widget field(TextEditingController c, String label, IconData icon,
            {FormFieldValidator<String>? validator, TextInputType? type, Iterable<String>? hints}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: TextFormField(
            controller: c,
            keyboardType: type,
            autofillHints: hints,
            validator: validator,
            decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
          ),
        );

    return AuthLayout(
      icon: Icons.business_center_outlined,
      title: context.tr('Create Employer account'),
      subtitle: context.tr('Publish jobs and review applicants in one dashboard.'),
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SocialSignInButtons(employer: true, onError: (m) => setState(() => _error = m)),
          field(_company, context.tr('Company name'), Icons.storefront_outlined, validator: (v) => Validators.required(context, v)),
          field(_contact, context.tr('Contact person'), Icons.person_outline, validator: (v) => Validators.required(context, v)),
          field(_phone, context.tr('Phone number'), Icons.phone_outlined,
              type: TextInputType.phone, validator: (v) => Validators.phone(context, v), hints: const [AutofillHints.telephoneNumber]),
          field(_email, context.tr('Business email'), Icons.email_outlined,
              type: TextInputType.emailAddress, validator: (v) => Validators.email(context, v), hints: const [AutofillHints.email]),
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
                : () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const LoginScreen(employer: true))),
            child: Text(context.tr('Already have an account? Log in')),
          ),
        ]),
      ),
    );
  }
}
