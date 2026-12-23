import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/shiromeda_palette.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../providers/auth_provider.dart';

class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() =>
      _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordCtrl = TextEditingController();
  final _confirmTextCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  bool _understoodConsequences = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _passwordCtrl.dispose();
    _confirmTextCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitDeletion() async {
    if (!_formKey.currentState!.validate() || !_understoodConsequences) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Final Confirmation'),
        content: const Text(
          'This will permanently delete your Shiromeda account and sign you out. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: ShiromedaColors.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Permanently Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final resultMessage = await ref.read(authProvider.notifier).deleteAccount(
          password: _passwordCtrl.text,
          reason: _reasonCtrl.text,
        );
    if (!mounted || resultMessage == null) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(resultMessage)),
    );
    context.go('/onboarding');
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final user = auth.user;

    return Scaffold(
      appBar: AppBar(title: const Text('Delete Account')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.palette.errorSoft,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: context.palette.error.withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          color: context.palette.error,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Permanent Account Deletion',
                          style: TextStyle(
                            color: context.palette.error,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '• Your profile, saved wishlist, and active product listings will be permanently removed.\n'
                      '• You will lose access to your order history and transaction records.\n'
                      '• Any remaining wallet balance should be used or resolved with support before deletion.',
                      style: TextStyle(
                        color: context.palette.error,
                        fontSize: 13,
                        height: 1.45,
                      ),
                    ),
                    if (user != null && user.walletBalance > 0) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Current wallet balance: ${Formatters.etb(user.walletBalance)}',
                        style: TextStyle(
                          color: context.palette.error,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: _passwordCtrl,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: 'Confirm Current Password',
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
                validator: (v) =>
                    Validators.requiredField(v, 'Current password'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _reasonCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Reason for leaving (Optional)',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _confirmTextCtrl,
                decoration: const InputDecoration(
                  labelText: 'Type DELETE to confirm',
                  hintText: 'DELETE',
                ),
                validator: (v) {
                  if (v?.trim().toUpperCase() != 'DELETE') {
                    return 'Please type DELETE to confirm';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              CheckboxListTile(
                value: _understoodConsequences,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: ShiromedaColors.error,
                onChanged: (val) =>
                    setState(() => _understoodConsequences = val ?? false),
                title: const Text(
                  'I understand that deleting my Shiromeda account is permanent and irreversible.',
                  style: TextStyle(fontSize: 13),
                ),
              ),
              if (auth.error != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: context.palette.errorSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    auth.error!,
                    style: TextStyle(color: context.palette.error),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.palette.error,
                  foregroundColor: Colors.white,
                ),
                onPressed:
                    (auth.isBusy || !_understoodConsequences)
                        ? null
                        : _submitDeletion,
                child: auth.isBusy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: ShiromedaColors.white,
                        ),
                      )
                    : const Text('Delete My Account Permanently'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
