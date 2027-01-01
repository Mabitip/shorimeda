import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/theme/shiromeda_palette.dart';
import '../providers/auth_provider.dart';
import '../providers/core_providers.dart';
import 'google_sign_in_web_button_stub.dart'
    if (dart.library.js_interop) 'google_sign_in_web_button_web.dart';

/// Clean horizontal `OR` divider separating primary email/password actions
/// from third-party Google authentication.
class OrDivider extends StatelessWidget {
  const OrDivider({super.key, this.label = 'OR'});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      children: [
        Expanded(child: Divider(height: 1, color: palette.divider)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: palette.secondaryText,
            ),
          ),
        ),
        Expanded(child: Divider(height: 1, color: palette.divider)),
      ],
    );
  }
}

/// Official-style "Continue with Google" button:
/// - On Android/iOS (and tests): renders a crisp Material button invoking
///   `GoogleSignIn.instance.authenticate()` cleanly.
/// - On Flutter Web (Chrome): initializes Google Identity Services once, listens
///   to `authenticationEvents`, and renders Google's official clickable GIS button.
class ContinueWithGoogleButton extends ConsumerStatefulWidget {
  const ContinueWithGoogleButton({
    super.key,
    required this.onPressed,
    this.isLoading = false,
    this.disabled = false,
    this.rememberMe = true,
  });

  final VoidCallback? onPressed;
  final bool isLoading;
  final bool disabled;
  final bool rememberMe;

  @override
  ConsumerState<ContinueWithGoogleButton> createState() =>
      _ContinueWithGoogleButtonState();
}

class _ContinueWithGoogleButtonState
    extends ConsumerState<ContinueWithGoogleButton> {
  Future<void>? _webInitFuture;
  StreamSubscription<String>? _tokenSub;
  StreamSubscription<String>? _errorSub;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      final service = ref.read(googleAuthServiceProvider);
      _webInitFuture = service.ensureInitialized();
      _tokenSub = service.webIdTokenEvents.listen((idToken) async {
        if (!mounted) return;
        await handleGoogleTokenFromWeb(
          context,
          ref,
          idToken: idToken,
          rememberMe: widget.rememberMe,
        );
      });
      _errorSub = service.webErrorEvents.listen((message) {
        if (!mounted) return;
        ref.read(authProvider.notifier).setError(message);
      });
    }
  }

  @override
  void dispose() {
    _tokenSub?.cancel();
    _errorSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final canTap = !widget.isLoading && !widget.disabled && widget.onPressed != null;

    if (kIsWeb) {
      return SizedBox(
        height: 50,
        width: double.infinity,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: FutureBuilder<void>(
          future: _webInitFuture,
          builder: (context, snapshot) {
            if (widget.isLoading) {
              return Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: palette.primaryGreen,
                  ),
                ),
              );
            }
            if (snapshot.connectionState == ConnectionState.done &&
                !snapshot.hasError) {
              return LayoutBuilder(
                builder: (context, constraints) {
                  final webBtn = buildWebGoogleRenderButton(
                    isDark: palette.isDark,
                    width: constraints.maxWidth.isFinite
                        ? constraints.maxWidth
                        : 320,
                  );
                  if (webBtn != null) {
                    return Container(
                      decoration: BoxDecoration(
                        color: palette.isDark
                            ? palette.elevatedSurface
                            : ShiromedaColors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(child: webBtn),
                    );
                  }
                  return _buildNativeButton(palette, canTap);
                },
              );
            }
            return _buildNativeButton(palette, canTap);
          },
        ),
        ),
      );
    }

    return _buildNativeButton(palette, canTap);
  }

  Widget _buildNativeButton(ShiromedaPalette palette, bool canTap) {
    return SizedBox(
      height: 50,
      width: double.infinity,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          backgroundColor:
              palette.isDark ? palette.elevatedSurface : ShiromedaColors.white,
          foregroundColor: palette.primaryText,
          disabledForegroundColor: palette.disabledText,
          side: BorderSide(
            color: palette.isDark ? palette.border : const Color(0xFFDADCE0),
            width: 1.2,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          elevation: 0,
        ),
        onPressed: canTap ? widget.onPressed : null,
        child: widget.isLoading
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: palette.primaryGreen,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const GoogleLogoMark(size: 20),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      'Continue with Google',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: canTap
                            ? palette.primaryText
                            : palette.disabledText,
                        letterSpacing: 0.1,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Official four-color Google "G" emblem drawn cleanly via vector paths.
class GoogleLogoMark extends StatelessWidget {
  const GoogleLogoMark({super.key, this.size = 20});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GoogleLogoPainter()),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final center = Offset(s / 2, s / 2);
    final radius = s * 0.42;
    final stroke = s * 0.18;

    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    final rect = Rect.fromCircle(center: center, radius: radius);

    arcPaint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -0.15, 1.05, false, arcPaint);

    arcPaint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 0.90, 1.55, false, arcPaint);

    arcPaint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 2.45, 1.15, false, arcPaint);

    arcPaint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, 3.60, 1.85, false, arcPaint);

    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTWH(
        center.dx,
        center.dy - stroke * 0.45,
        radius + stroke * 0.48,
        stroke * 0.9,
      ),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Interactive confirmation dialog when Google returns an email matching an
/// existing password-protected Shiromeda account (`ACCOUNT_LINK_REQUIRED`).
class GoogleAccountLinkDialog {
  static Future<bool> show(BuildContext context, {required String email}) async {
    final palette = context.palette;
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: CircleAvatar(
          radius: 24,
          backgroundColor: palette.greenSoft,
          child: const GoogleLogoMark(size: 22),
        ),
        title: const Text(
          'Account Already Exists',
          textAlign: TextAlign.center,
        ),
        content: Text(
          'An existing Shiromeda account for $email was found. Link Google Sign-In to keep your existing wallet balance, products, messages, and orders?',
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Link & Continue'),
          ),
        ],
      ),
    );
    return result == true;
  }
}

Future<void> handleGoogleSignInFlow(
  BuildContext context,
  WidgetRef ref, {
  bool rememberMe = true,
}) async {
  final notifier = ref.read(authProvider.notifier);
  final outcome = await notifier.signInWithGoogle(rememberMe: rememberMe);
  if (!context.mounted) return;
  await _finishGoogleOutcome(
    context,
    ref,
    outcome,
    rememberMe: rememberMe,
  );
}

Future<void> handleGoogleTokenFromWeb(
  BuildContext context,
  WidgetRef ref, {
  required String idToken,
  bool rememberMe = true,
}) async {
  final notifier = ref.read(authProvider.notifier);
  final outcome = await notifier.signInWithVerifiedGoogleIdToken(
    idToken,
    rememberMe: rememberMe,
  );
  if (!context.mounted) return;
  await _finishGoogleOutcome(
    context,
    ref,
    outcome,
    rememberMe: rememberMe,
  );
}

Future<void> _finishGoogleOutcome(
  BuildContext context,
  WidgetRef ref,
  GoogleAuthOutcome outcome, {
  required bool rememberMe,
}) async {
  if (outcome.cancelled) return;
  if (outcome.requiresLinkConfirmation && outcome.pendingIdToken != null) {
    final confirmed = await GoogleAccountLinkDialog.show(
      context,
      email: outcome.linkEmail ?? 'your account',
    );
    if (!context.mounted || !confirmed) return;
    final linked = await ref.read(authProvider.notifier).confirmGoogleAccountLink(
          idToken: outcome.pendingIdToken!,
          rememberMe: rememberMe,
        );
    if (!context.mounted) return;
    if (linked.authenticated) {
      context.go('/home');
    }
    return;
  }
  if (outcome.authenticated) {
    context.go('/home');
  }
}
