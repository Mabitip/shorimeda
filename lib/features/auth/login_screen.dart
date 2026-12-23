import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/shiromeda_palette.dart';
import '../../core/utils/validators.dart';
import '../../providers/auth_provider.dart';
import '../../providers/core_providers.dart';
import '../../widgets/google_sign_in_button.dart';
import '../../widgets/shiromeda_logo.dart';
import '../../widgets/tibeb_pattern.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifierCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _rememberMe = true;

  @override
  void initState() {
    super.initState();
    final cache = ref.read(localCacheServiceProvider);
    _rememberMe = cache.getRememberMe();
    final remembered = cache.getRememberedIdentifier();
    if (_rememberMe && remembered != null && remembered.isNotEmpty) {
      _identifierCtrl.text = remembered;
    }
  }

  @override
  void dispose() {
    _identifierCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final res = await ref.read(authProvider.notifier).login(
          identifier: _identifierCtrl.text,
          password: _passwordCtrl.text,
          rememberMe: _rememberMe,
        );
    if (!mounted || res == null) return;
    if (res.requiresOtp) {
      context.push(
        '/otp',
        extra: {
          'identifier': _identifierCtrl.text.trim(),
          'otpReference': res.otpReference,
          'purpose': 'login',
        },
      );
    } else {
      context.go('/home');
    }
  }

  Future<void> _continueWithGoogle() => handleGoogleSignInFlow(
        context,
        ref,
        rememberMe: _rememberMe,
      );

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final palette = context.palette;

    return Scaffold(
      appBar: AppBar(
        title: const ShiromedaLogo(size: 28, wordmarkSize: 19),
        actions: [
          TextButton(
            onPressed: () => context.go('/home'),
            child: const Text('Browse as Guest'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: TibebCulturalBackground(
        patternOpacity: 0.05,
        child: SafeArea(
          child: Column(
            children: [
              const TibebWovenStrip(height: 5),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 8),
                Text(
                  'Welcome Back',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  'Sign in with your email address or Ethiopian phone number.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: palette.secondaryText,
                      ),
                ),
                const SizedBox(height: 24),

                if (auth.error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: palette.errorSoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: palette.error.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          auth.error!,
                          style: TextStyle(color: palette.error, fontSize: 13.5),
                        ),
                        if (auth.isRetryableError) ...[
                          const SizedBox(height: 8),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(0, 32),
                            ),
                            onPressed: auth.isGoogleBusy ? null : _continueWithGoogle,
                            icon: const Icon(Icons.refresh_rounded, size: 16),
                            label: const Text('Retry'),
                          ),
                        ],
                        if (auth.requiresVerification &&
                            _identifierCtrl.text.trim().isNotEmpty) ...[
                          const SizedBox(height: 8),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(0, 32),
                            ),
                            onPressed: () {
                              context.push(
                                '/otp',
                                extra: {
                                  'identifier': _identifierCtrl.text.trim(),
                                  'purpose': 'register',
                                },
                              );
                            },
                            icon: const Icon(Icons.verified_outlined, size: 16),
                            label: const Text('Verify Account via OTP'),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                TextFormField(
                  controller: _identifierCtrl,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Email or Phone Number',
                    hintText: 'hanna@shiromeda.et or +2519...',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                  validator: Validators.emailOrEthiopianPhone,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _passwordCtrl,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                  validator: (v) => Validators.requiredField(v, 'Password'),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Checkbox(
                      value: _rememberMe,
                      onChanged: (val) =>
                          setState(() => _rememberMe = val ?? true),
                    ),
                    GestureDetector(
                      onTap: () => setState(() => _rememberMe = !_rememberMe),
                      child: const Text(
                        'Remember me',
                        style: TextStyle(fontSize: 13.5),
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => context.push('/forgot-password'),
                      child: const Text('Forgot password?'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed:
                      (auth.isBusy || auth.isGoogleBusy) ? null : _submit,
                  child: auth.isBusy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Sign In'),
                ),
                const SizedBox(height: 18),
                const OrDivider(),
                const SizedBox(height: 18),
                ContinueWithGoogleButton(
                  isLoading: auth.isGoogleBusy,
                  disabled: auth.isBusy,
                  rememberMe: _rememberMe,
                  onPressed: _continueWithGoogle,
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      "Don't have an account? ",
                      style: TextStyle(color: palette.secondaryText),
                    ),
                    GestureDetector(
                      onTap: () => context.push('/register'),
                      child: Text(
                        'Create Account',
                        style: TextStyle(
                          color: palette.primaryGreen,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
