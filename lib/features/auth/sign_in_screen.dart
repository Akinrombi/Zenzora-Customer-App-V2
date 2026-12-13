import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../shared/widgets/premium_motion.dart';
import '../../theme/zenzora_theme.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, required this.backendReady});
  final bool backendReady;
  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final email = TextEditingController();
  final password = TextEditingController();
  final fullName = TextEditingController();
  bool createAccount = false;
  bool busy = false;
  String? message;
  int errorKey = 0;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    fullName.dispose();
    super.dispose();
  }

  void showError(String text) {
    setState(() {
      message = text;
      errorKey++;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        backgroundColor: ZenzoraTheme.danger,
        content: Text(text),
      ));
  }

  Future<void> submit() async {
    if (!widget.backendReady) {
      showError('Sign-in is not connected yet. Please try again later.');
      return;
    }
    if (createAccount && fullName.text.trim().isEmpty) {
      showError('Enter your full name first.');
      return;
    }
    if (email.text.trim().isEmpty || !email.text.contains('@') || password.text.length < 6) {
      showError('Enter a valid email and a password with at least 6 characters.');
      return;
    }
    setState(() { busy = true; message = null; });
    try {
      final auth = Supabase.instance.client.auth;
      if (createAccount) {
        await auth.signUp(
          email: email.text.trim(),
          password: password.text,
          data: {'full_name': fullName.text.trim()},
        );
        if (mounted) {
          setState(() => message = 'Account request submitted. Check your email if confirmation is enabled.');
        }
      } else {
        await auth.signInWithPassword(
          email: email.text.trim(),
          password: password.text,
        );
      }
    } on AuthException catch (error) {
      if (mounted) showError(error.message);
    } catch (error) {
      debugPrint('Auth request failed: $error');
      if (mounted) showError('Could not complete sign-in. Check your connection and try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2F3EC),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text('Z', style: TextStyle(
                    fontSize: 38, fontWeight: FontWeight.w900, color: ZenzoraTheme.green,
                  )),
                ),
                const SizedBox(height: 28),
                Text(
                  createAccount ? 'Create your account' : 'Good food. Easy living.',
                  style: const TextStyle(fontSize: 29, fontWeight: FontWeight.w900, color: ZenzoraTheme.ink),
                ),
                const SizedBox(height: 8),
                Text(
                  createAccount
                      ? 'Join Zenzora for food and everyday essentials.'
                      : 'Sign in to order food, groceries and everyday essentials.',
                  style: const TextStyle(color: ZenzoraTheme.muted, height: 1.45),
                ),
                const SizedBox(height: 28),
                ShakeOnError(
                  errorKey: errorKey,
                  child: Column(
                    children: [
                      if (createAccount) ...[
                        TextField(
                          controller: fullName,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(labelText: 'Full name'),
                        ),
                        const SizedBox(height: 14),
                      ],
                      TextField(
                        controller: email,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        decoration: const InputDecoration(labelText: 'Email address'),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: password,
                        obscureText: true,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => busy ? null : submit(),
                        decoration: const InputDecoration(labelText: 'Password'),
                      ),
                    ],
                  ),
                ),
                if (message != null) ...[
                  const SizedBox(height: 14),
                  Text(message!, style: const TextStyle(
                    color: ZenzoraTheme.danger, fontWeight: FontWeight.w600,
                  )),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  height: 54,
                  child: FilledButton(
                    onPressed: busy ? null : submit,
                    child: busy
                        ? const SizedBox(
                            width: 22, height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white,
                            ),
                          )
                        : Text(createAccount ? 'Create account' : 'Sign in'),
                  ),
                ),
                TextButton(
                  onPressed: busy ? null : () => setState(() {
                    createAccount = !createAccount;
                    message = null;
                  }),
                  child: Text(
                    createAccount ? 'Already have an account? Sign in' : 'New to Zenzora? Create account',
                    style: const TextStyle(color: ZenzoraTheme.green, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
