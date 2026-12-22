import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/shiromeda_palette.dart';
import '../../providers/auth_provider.dart';
import '../../providers/core_providers.dart';

enum OtpPurpose {
  registration,
  login,
  passwordReset,
  contactChange;

  static OtpPurpose fromString(String? raw) {
    switch (raw) {
      case 'password_reset':
        return OtpPurpose.passwordReset;
      case 'contact_change':
        return OtpPurpose.contactChange;
      case 'login':
        return OtpPurpose.login;
      default:
        return OtpPurpose.registration;
    }
  }

  String get apiValue => switch (this) {
        OtpPurpose.passwordReset => 'password_reset',
        OtpPurpose.contactChange => 'contact_change',
        OtpPurpose.login => 'login',
        OtpPurpose.registration => 'registration',
      };
}

class OtpVerificationScreen extends ConsumerStatefulWidget {
  const OtpVerificationScreen({
    super.key,
    this.identifier,
    this.otpReference,
    this.purpose,
  });

  final String? identifier;
  final String? otpReference;
  final String? purpose;

  @override
  ConsumerState<OtpVerificationScreen> createState() =>
      _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends ConsumerState<OtpVerificationScreen> {
  static const int _otpLength = 6;
  static const int _maxAttempts = 5;

  late final List<TextEditingController> _controllers;
  late final List<FocusNode> _focusNodes;
  late final OtpPurpose _purpose;

  Timer? _timer;
  int _secondsRemaining = 60;
  int _failedAttempts = 0;
  bool _isExpired = false;
  bool _isLockedOut = false;
  bool _isSubmitting = false;
  bool _isResending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _purpose = OtpPurpose.fromString(widget.purpose);
    _controllers = List.generate(_otpLength, (_) => TextEditingController());
    _focusNodes = List.generate(_otpLength, (_) => FocusNode());
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() {
      _secondsRemaining = 60;
      _isExpired = false;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_secondsRemaining <= 1) {
        t.cancel();
        if (mounted) {
          setState(() {
            _secondsRemaining = 0;
            _isExpired = true;
          });
        }
      } else {
        if (mounted) setState(() => _secondsRemaining--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  String get _currentCode => _controllers.map((c) => c.text.trim()).join();

  void _onBoxChanged(int index, String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 1) {
      // Paste support across all 6 boxes
      for (var i = 0; i < _otpLength; i++) {
        _controllers[i].text = i < digits.length ? digits[i] : '';
      }
      final nextIndex =
          digits.length >= _otpLength ? _otpLength - 1 : digits.length;
      _focusNodes[nextIndex].requestFocus();
      setState(() => _error = null);
      if (digits.length >= _otpLength) {
        _verify();
      }
      return;
    }

    if (digits.isEmpty) {
      _controllers[index].clear();
      if (index > 0) {
        _focusNodes[index - 1].requestFocus();
      }
      setState(() => _error = null);
      return;
    }

    _controllers[index].text = digits;
    _controllers[index].selection = const TextSelection.collapsed(offset: 1);
    setState(() => _error = null);

    if (index < _otpLength - 1) {
      _focusNodes[index + 1].requestFocus();
    } else {
      _focusNodes[index].unfocus();
      if (_currentCode.length == _otpLength) {
        _verify();
      }
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final raw = data?.text ?? '';
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No numeric OTP code found in clipboard.')),
      );
      return;
    }
    for (var i = 0; i < _otpLength; i++) {
      _controllers[i].text = i < digits.length ? digits[i] : '';
    }
    setState(() => _error = null);
    if (digits.length >= _otpLength) {
      _verify();
    }
  }

  Future<void> _verify() async {
    if (_isSubmitting || _isLockedOut) return;
    final code = _currentCode;
    if (code.length != _otpLength) {
      setState(() => _error = 'Please enter all 6 digits of the OTP code.');
      return;
    }
    if (_isExpired) {
      setState(() =>
          _error = 'This OTP code has expired. Please tap Resend Code.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      if (_purpose == OtpPurpose.passwordReset) {
        final res = await ref.read(authRepositoryProvider).verifyOtp(
              code: code,
              identifier: widget.identifier,
              otpReference: widget.otpReference,
              purpose: _purpose.apiValue,
            );
        if (!mounted) return;
        setState(() => _isSubmitting = false);
        context.pushReplacement(
          '/reset-password',
          extra: {
            'identifier': widget.identifier,
            'otpReference': widget.otpReference,
            'code': code,
            'resetToken': res.resetToken,
          },
        );
        return;
      }

      if (_purpose == OtpPurpose.contactChange) {
        final ok = await ref.read(authProvider.notifier).verifyContactChange(
              code: code,
              identifier: widget.identifier,
              otpReference: widget.otpReference,
            );
        if (!mounted) return;
        setState(() => _isSubmitting = false);
        if (ok) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: context.palette.primaryGreen,
              content: const Text('Contact information verified successfully.'),
            ),
          );
          context.pop(true);
        } else {
          _handleInvalidAttempt(ref.read(authProvider).error);
        }
        return;
      }

      final ok = await ref.read(authProvider.notifier).verifyOtp(
            code: code,
            identifier: widget.identifier,
            otpReference: widget.otpReference,
            purpose: _purpose.apiValue,
          );
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      if (ok) {
        context.go('/home');
      } else {
        _handleInvalidAttempt(ref.read(authProvider).error);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      if (e.isOtpExpired) {
        setState(() {
          _isExpired = true;
          _error = 'OTP code expired. Please request a new code.';
        });
      } else if (e.isOtpMaxAttempts || e.isRateLimited) {
        setState(() {
          _isLockedOut = true;
          _error = e.message;
        });
      } else {
        _handleInvalidAttempt(e.message);
      }
    }
  }

  void _handleInvalidAttempt(String? serverMessage) {
    _failedAttempts++;
    for (final c in _controllers) {
      c.clear();
    }
    _focusNodes.first.requestFocus();
    if (_failedAttempts >= _maxAttempts) {
      setState(() {
        _isLockedOut = true;
        _error =
            'Maximum verification attempts reached. Please resend a new code or try later.';
      });
    } else {
      setState(() {
        _error = serverMessage ??
            'Invalid OTP code. ${_maxAttempts - _failedAttempts} attempts remaining.';
      });
    }
  }

  Future<void> _resend() async {
    if (_isResending || _secondsRemaining > 0) return;
    setState(() {
      _isResending = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).resendOtp(
            identifier: widget.identifier,
            otpReference: widget.otpReference,
            purpose: _purpose.apiValue,
          );
      if (!mounted) return;
      for (final c in _controllers) {
        c.clear();
      }
      _failedAttempts = 0;
      _isLockedOut = false;
      _startTimer();
      _focusNodes.first.requestFocus();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('A new verification code has been sent.')),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _isResending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final title = _purpose == OtpPurpose.passwordReset
        ? 'Verify Reset Code'
        : 'Verify OTP';

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Enter the 6-digit verification code sent to ${widget.identifier ?? 'your phone or email'}.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: palette.secondaryText,
                  ),
            ),
            const SizedBox(height: 22),

            if (_error != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: palette.errorSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _error!,
                  style: TextStyle(color: palette.error),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // 6 individual OTP boxes with paste & auto-focus support
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(_otpLength, (i) {
                return SizedBox(
                  width: 48,
                  height: 58,
                  child: TextField(
                    controller: _controllers[i],
                    focusNode: _focusNodes[i],
                    enabled: !_isLockedOut && !_isSubmitting,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    maxLength: _otpLength,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                    decoration: InputDecoration(
                      counterText: '',
                      contentPadding: EdgeInsets.zero,
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: Theme.of(context).dividerColor,
                          width: 1.3,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: palette.primaryGreen,
                          width: 1.8,
                        ),
                      ),
                    ),
                    onChanged: (val) => _onBoxChanged(i, val),
                  ),
                );
              }),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _pasteFromClipboard,
                icon: const Icon(Icons.content_paste_rounded, size: 16),
                label: const Text('Paste Code'),
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed:
                  (_isSubmitting || _isLockedOut) ? null : _verify,
              child: _isSubmitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Verify & Continue'),
            ),
            const SizedBox(height: 16),
            Center(
              child: TextButton(
                onPressed:
                    (_secondsRemaining == 0 && !_isResending) ? _resend : null,
                child: Text(
                  _isResending
                      ? 'Sending...'
                      : _secondsRemaining > 0
                          ? 'Resend code in ${_secondsRemaining}s'
                          : 'Resend Verification Code',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
