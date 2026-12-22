import 'package:flutter/material.dart';
import '../core/theme/shiromeda_colors.dart';
import '../core/utils/validators.dart';

/// Shared password strength indicator & criteria checklist used in
/// registration, password reset, and change-password screens.
class PasswordStrengthMeter extends StatelessWidget {
  const PasswordStrengthMeter({super.key, required this.password});

  final String password;

  @override
  Widget build(BuildContext context) {
    if (password.isEmpty) return const SizedBox.shrink();
    final report = Validators.evaluatePassword(password);

    final color = switch (report.strength) {
      PasswordStrength.weak => ShiromedaColors.error,
      PasswordStrength.fair => ShiromedaColors.ethiopianGoldDark,
      PasswordStrength.good => ShiromedaColors.info,
      PasswordStrength.strong => ShiromedaColors.success,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: report.strength.progress,
                  minHeight: 5,
                  backgroundColor: Theme.of(context).dividerColor,
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              report.strength.label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            _Criterion(label: '8+ chars', met: report.hasMinLength),
            _Criterion(label: 'Uppercase', met: report.hasUppercase),
            _Criterion(label: 'Lowercase', met: report.hasLowercase),
            _Criterion(label: 'Number', met: report.hasDigit),
          ],
        ),
      ],
    );
  }
}

class _Criterion extends StatelessWidget {
  const _Criterion({required this.label, required this.met});

  final String label;
  final bool met;

  @override
  Widget build(BuildContext context) {
    final color =
        met ? ShiromedaColors.success : Theme.of(context).textTheme.bodySmall?.color;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          met ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
          size: 13,
          color: color,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: met ? FontWeight.w600 : FontWeight.w400,
            color: color,
          ),
        ),
      ],
    );
  }
}
