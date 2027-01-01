import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config.dart';
import '../theme.dart';

/// Must be listed in Supabase under Authentication > URL Configuration.
const loginRedirect = 'chessanalyzer://login-callback';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginState();
}

class _LoginState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _signUp = false;
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _show(String message, {bool? signUp}) {
    if (!mounted) return;
    setState(() {
      _message = message;
      _signUp = signUp ?? _signUp;
    });
  }

  Future<void> _google() async {
    setState(() => _message = null);
    try {
      final opened = await supabase.auth.signInWithOAuth(OAuthProvider.google,
          redirectTo: loginRedirect, authScreenLaunchMode: LaunchMode.externalApplication);
      if (!opened) _show('Could not open the browser.');
    } on AuthException catch (e) {
      _show(e.message);
    } catch (_) {
      _show('Something went wrong. Try again.');
    }
  }

  /// A successful sign in needs nothing here: main.dart swaps in the home page.
  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    final email = _email.text.trim();
    try {
      if (_signUp) {
        final result = await supabase.auth
            .signUp(email: email, password: _password.text, emailRedirectTo: loginRedirect);
        if (result.session == null) {
          _show('Check your email to confirm your account, then sign in.', signUp: false);
        }
      } else {
        await supabase.auth.signInWithPassword(email: email, password: _password.text);
      }
    } on AuthRetryableFetchException {
      _show('No connection. Check your internet and try again.');
    } on AuthException catch (e) {
      _show(e.message);
    } catch (_) {
      _show('Something went wrong. Try again.');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => WoodScaffold(
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(children: [
                Image.asset('assets/pieces/wk.png', width: 96),
                const SizedBox(height: 8),
                const Text('Chess Analyzer',
                    style: TextStyle(fontFamily: 'serif', fontSize: 30, fontWeight: FontWeight.bold, color: cream)),
                const SizedBox(height: 24),
                Panel(
                  child: Form(
                    key: _form,
                    child: AutofillGroup(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        OutlinedButton.icon(
                          onPressed: _busy ? null : _google,
                          style: OutlinedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black87),
                          icon: Image.asset('assets/google.png', width: 20, height: 20),
                          label: const Text('Continue with Google'),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Text('or use your email', textAlign: TextAlign.center),
                        ),
                        TextFormField(
                          controller: _email,
                          enabled: !_busy,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.email],
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(labelText: 'Email'),
                          validator: (v) => (v ?? '').contains('@') ? null : 'Enter your email',
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _password,
                          enabled: !_busy,
                          obscureText: true,
                          autofillHints: [_signUp ? AutofillHints.newPassword : AutofillHints.password],
                          onFieldSubmitted: (_) => _submit(),
                          decoration: const InputDecoration(labelText: 'Password'),
                          validator: (v) => (v ?? '').length >= 6 ? null : 'At least 6 characters',
                        ),
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: _busy ? null : _submit,
                          child: Text(_signUp ? 'Create account' : 'Sign in'),
                        ),
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => setState(() {
                                    _signUp = !_signUp;
                                    _message = null;
                                  }),
                          child: Text(_signUp ? 'I already have an account' : 'Create a new account'),
                        ),
                        if (_message != null) Text(_message!, textAlign: TextAlign.center),
                      ]),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
      );
}
