import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../shared/widgets/premium_motion.dart';
import '../../theme/zenzora_theme.dart';
import '../home/home_screen.dart';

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
  final phone = TextEditingController();
  bool createAccount = false;
  bool busy = false;
  bool showPassword = false;
  String? message;
  int errorKey = 0;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    fullName.dispose();
    phone.dispose();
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
      showError('Zenzora connection is unavailable. Please try again later.');
      return;
    }
    if (createAccount &&
        (fullName.text.trim().isEmpty || phone.text.trim().isEmpty)) {
      showError('Enter your full name and phone number.');
      return;
    }
    final minimumPasswordLength = createAccount ? 8 : 6;
    if (email.text.trim().isEmpty ||
        !email.text.contains('@') ||
        password.text.length < minimumPasswordLength) {
      showError('Enter a valid email and a password with at least $minimumPasswordLength characters.');
      return;
    }
    setState(() => busy = true);
    try {
      final auth = Supabase.instance.client.auth;
      if (createAccount) {
        await auth.signUp(
          email: email.text.trim(),
          password: password.text,
          data: {
            'full_name': fullName.text.trim(),
            'phone': phone.text.trim(),
          },
        );
        if (mounted) {
          setState(() => message =
              'Account created. Check your email if confirmation is required.');
        }
      } else {
        // The sign-in screen is only shown when there is no active session.
        // Clear any expired local-only auth state before starting a fresh login.
        try {
          await auth.signOut(scope: SignOutScope.local);
        } catch (_) {
          // A stale local token must not prevent a fresh password sign-in.
        }
        await auth.signInWithPassword(
          email: email.text.trim(),
          password: password.text,
        ).timeout(const Duration(seconds: 25));
      }
    } on AuthException catch (error) {
      if (mounted) showError(error.message);
    } on TimeoutException {
      if (mounted) {
        showError('Sign-in is taking too long. Check your internet connection and try again. Your account and password have not been changed.');
      }
    } catch (_) {
      if (mounted) {
        showError('Could not complete sign-in. Check your connection and try again.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> forgot() async {
    if (email.text.trim().isEmpty || !email.text.contains('@')) {
      showError('Enter your email address first.');
      return;
    }
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(email.text.trim()).timeout(const Duration(seconds: 20));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password reset email requested.')),
        );
      }
    } on TimeoutException {
      if (mounted) showError('The request timed out. Check your internet connection and try again.');
    } catch (_) {
      if (mounted) showError('Could not send password reset email.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
                    width: 72,
                    height: 72,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE2F3EC),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: const Text(
                      'Z',
                      style: TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.w900,
                        color: ZenzoraTheme.green,
                      ),
                    ),
                  ),
                  const SizedBox(height: 26),
                  Text(
                    createAccount ? 'Create your account' : 'Good food. Easy living.',
                    style: const TextStyle(
                      fontSize: 29,
                      fontWeight: FontWeight.w900,
                      color: ZenzoraTheme.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    createAccount
                        ? 'Join Zenzora for food and everyday essentials.'
                        : 'Sign in to order food, groceries and everyday essentials.',
                    style: const TextStyle(
                      color: ZenzoraTheme.muted,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 25),
                  ShakeOnError(
                    errorKey: errorKey,
                    child: Column(
                      children: [
                        if (createAccount) ...[
                          TextField(
                            controller: fullName,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(labelText: 'Full name'),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: phone,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(labelText: 'Phone number'),
                          ),
                          const SizedBox(height: 12),
                        ],
                        TextField(
                          controller: email,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.email],
                          decoration: const InputDecoration(
                            labelText: 'Email address',
                            prefixIcon: Icon(Icons.email_outlined),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: password,
                          obscureText: !showPassword,
                          onSubmitted: (_) {
                            if (!busy) submit();
                          },
                          decoration: InputDecoration(
                            labelText: 'Password',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              onPressed: () =>
                                  setState(() => showPassword = !showPassword),
                              icon: Icon(showPassword
                                  ? Icons.visibility_off
                                  : Icons.visibility),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: busy ? null : forgot,
                      child: const Text('Forgot password?'),
                    ),
                  ),
                  if (message != null)
                    Text(
                      message!,
                      style: const TextStyle(
                        color: ZenzoraTheme.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 54,
                    child: FilledButton(
                      onPressed: busy ? null : submit,
                      child: busy
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(createAccount ? 'Create account' : 'Sign in'),
                    ),
                  ),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => setState(() {
                              createAccount = !createAccount;
                              message = null;
                            }),
                    child: Text(
                      createAccount
                          ? 'Already have an account? Sign in'
                          : 'New to Zenzora? Create account',
                      style: const TextStyle(
                        color: ZenzoraTheme.green,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (widget.backendReady)
                    TextButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const HomeScreen()),
                      ),
                      child: const Text(
                        'Continue as Guest • Browse only',
                        style: TextStyle(color: ZenzoraTheme.muted),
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
}
