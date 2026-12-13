import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    fullName.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!widget.backendReady) {
      setState(() => message = 'Supabase build settings are missing. Add SUPABASE_URL and SUPABASE_ANON_KEY to enable sign-in.');
      return;
    }
    if (email.text.trim().isEmpty || password.text.length < 6) {
      setState(() => message = 'Enter your email and a password with at least 6 characters.');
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
        if (mounted) setState(() => message = 'Account request submitted. Check your email if confirmation is enabled.');
      } else {
        await auth.signInWithPassword(email: email.text.trim(), password: password.text);
      }
    } on AuthException catch (error) {
      if (mounted) setState(() => message = error.message);
    } catch (error) {
      debugPrint('Auth request failed: $error');
      if (mounted) setState(() => message = 'Could not complete sign-in. Please try again.');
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
                  width: 68, height: 68, alignment: Alignment.center,
                  decoration: BoxDecoration(color: const Color(0xFFE2F3EC), borderRadius: BorderRadius.circular(20)),
                  child: const Text('Z', style: TextStyle(fontSize: 38, fontWeight: FontWeight.w900, color: Color(0xFF087F5B))),
                ),
                const SizedBox(height: 28),
                Text(createAccount ? 'Create your account' : 'Good food. Easy living.', style: const TextStyle(fontSize: 29, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(createAccount ? 'Join Zenzora for food and everyday essentials.' : 'Sign in to order food, groceries and everyday essentials.', style: const TextStyle(color: Color(0xFF68766F))),
                const SizedBox(height: 28),
                if (createAccount) ...[
                  TextField(controller: fullName, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Full name')),
                  const SizedBox(height: 14),
                ],
                TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email address')),
                const SizedBox(height: 14),
                TextField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
                const SizedBox(height: 18),
                if (message != null) ...[
                  Text(message!, style: const TextStyle(color: Color(0xFFB45309))),
                  const SizedBox(height: 12),
                ],
                SizedBox(height: 54, child: FilledButton(
                  onPressed: busy ? null : submit,
                  child: busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)) : Text(createAccount ? 'Create account' : 'Sign in'),
                )),
                TextButton(
                  onPressed: busy ? null : () => setState(() { createAccount = !createAccount; message = null; }),
                  child: Text(createAccount ? 'Already have an account? Sign in' : 'New to Zenzora? Create account'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
