import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import '../../core/theme/shiromeda_palette.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/local_media_helper.dart';
import '../../core/utils/validators.dart';
import '../../models/wallet_model.dart';
import '../../providers/wallet_provider.dart';

class TopUpScreen extends ConsumerStatefulWidget {
  const TopUpScreen({super.key});

  @override
  ConsumerState<TopUpScreen> createState() => _TopUpScreenState();
}

class _TopUpScreenState extends ConsumerState<TopUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _ocrConfirmKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController(text: '200');
  final _txRefCtrl = TextEditingController();
  final _senderNameCtrl = TextEditingController();
  final _senderPhoneCtrl = TextEditingController();
  final _txDateCtrl = TextEditingController();

  final ImagePicker _picker = ImagePicker();
  String? _selectedMethodCode;
  String? _pendingAttemptKey;
  File? _receiptFile;
  WalletTopUpRequestModel? _analyzedRequest;
  bool _submittedSuccess = false;

  static const _presets = [50, 100, 200, 500, 1000];

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      await ref.read(walletProvider.notifier).loadWallet();
      final methods = ref.read(walletProvider).paymentMethods;
      if (mounted && methods.isNotEmpty && _selectedMethodCode == null) {
        setState(() => _selectedMethodCode = methods.first.code);
      }
    });
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _txRefCtrl.dispose();
    _senderNameCtrl.dispose();
    _senderPhoneCtrl.dispose();
    _txDateCtrl.dispose();
    super.dispose();
  }

  PaymentMethodModel? _selectedMethod(List<PaymentMethodModel> methods) {
    if (_selectedMethodCode == null) return null;
    for (final m in methods) {
      if (m.code == _selectedMethodCode) return m;
    }
    return null;
  }

  Future<void> _pickReceipt(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      imageQuality: 92,
      maxWidth: 2200,
    );
    if (picked == null) return;
    await LocalMediaHelper.registerXFile(picked);
    final file = File(picked.path);
    final size = await LocalMediaHelper.length(file);
    if (!mounted) return;
    if (size <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selected receipt file is empty.')),
      );
      return;
    }
    if (size > 8 * 1024 * 1024) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Receipt file exceeds the 8 MB limit. Pick a smaller screenshot.'),
        ),
      );
      return;
    }

    setState(() {
      _receiptFile = file;
    });
  }

  Future<void> _uploadAndAnalyze() async {
    if (ref.read(walletProvider).isProcessing) return;
    if (!_formKey.currentState!.validate()) return;

    final methodCode = _selectedMethodCode;
    if (methodCode == null || methodCode.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No active payment method available from backend.'),
        ),
      );
      return;
    }
    if (_receiptFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please attach your payment receipt screenshot first.'),
        ),
      );
      return;
    }

    WalletTopUpRequestModel? reqResult;
    if (_analyzedRequest != null && !_analyzedRequest!.lockedForUserEdit) {
      reqResult = await ref
          .read(walletProvider.notifier)
          .replaceReceiptAndAnalyze(
            requestId: _analyzedRequest!.id,
            receiptFile: _receiptFile!,
          );
    } else {
      _pendingAttemptKey ??= const Uuid().v4();
      final amount = double.parse(_amountCtrl.text.trim());
      reqResult = await ref
          .read(walletProvider.notifier)
          .uploadReceiptAndAnalyze(
            paymentProvider: methodCode,
            requestedAmount: amount,
            receiptFile: _receiptFile!,
            idempotencyKey: _pendingAttemptKey,
          );
    }

    if (!mounted || reqResult == null) return;
    _pendingAttemptKey = null;

    setState(() {
      _analyzedRequest = reqResult;
      _txRefCtrl.text = reqResult!.transactionReference ?? '';
      _senderNameCtrl.text = reqResult.senderName ?? '';
      _senderPhoneCtrl.text = reqResult.senderPhone ?? '';
      _txDateCtrl.text = reqResult.transactionDate ?? '';
    });
  }

  Future<void> _confirmAndSubmit() async {
    if (_analyzedRequest == null || ref.read(walletProvider).isProcessing) {
      return;
    }
    if (!_ocrConfirmKey.currentState!.validate()) return;

    final ok = await ref.read(walletProvider.notifier).confirmAndSubmitTopUp(
          requestId: _analyzedRequest!.id,
          transactionReference: _txRefCtrl.text.trim(),
          confirmedAmount: double.tryParse(_amountCtrl.text.trim()),
          senderName: _senderNameCtrl.text.trim(),
          senderPhone: _senderPhoneCtrl.text.trim(),
          transactionDate: _txDateCtrl.text.trim(),
        );
    if (!mounted) return;
    if (ok) {
      setState(() => _submittedSuccess = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wallet = ref.watch(walletProvider);
    final methods = wallet.paymentMethods;
    final selectedMethod = _selectedMethod(methods);
    final minAmount = selectedMethod?.minAmount ?? 10;
    final maxAmount = selectedMethod?.maxAmount ?? 100000;
    final presets = selectedMethod?.presetAmounts ?? _presets;

    final parsedAmount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    final feeAmount = selectedMethod == null || parsedAmount <= 0
        ? 0.0
        : (parsedAmount * selectedMethod.feePercent / 100) +
            selectedMethod.flatFee;
    final totalPayable = parsedAmount + feeAmount;

    if (_submittedSuccess) {
      return Scaffold(
        appBar: AppBar(title: const Text('Top-Up Submitted')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: context.palette.greenSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.verified_outlined,
                  size: 56,
                  color: context.palette.primaryGreen,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Submitted for Finance Verification',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 10),
              Text(
                'Your receipt and transaction reference (${_txRefCtrl.text.trim()}) have been locked for review. Your wallet will be credited automatically once our finance team confirms the settlement.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Back to Wallet'),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _analyzedRequest == null
              ? 'Top Up Wallet'
              : 'Review Extracted Receipt',
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: _analyzedRequest != null
            ? _buildOcrReviewStep(context, wallet)
            : _buildUploadStep(
                context,
                wallet,
                methods,
                selectedMethod,
                minAmount,
                maxAmount,
                presets,
                feeAmount,
                totalPayable,
              ),
      ),
    );
  }

  Widget _buildUploadStep(
    BuildContext context,
    WalletState wallet,
    List<PaymentMethodModel> methods,
    PaymentMethodModel? selectedMethod,
    double minAmount,
    double maxAmount,
    List<int> presets,
    double feeAmount,
    double totalPayable,
  ) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Available Balance',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  Text(
                    Formatters.etb(wallet.summary?.balance ?? 0),
                    style: TextStyle(
                      color: context.palette.primaryGreen,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            '1. Choose Payment Account & Copy Number',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          const SizedBox(height: 10),
          if (wallet.isLoading && methods.isEmpty)
            const Center(child: CircularProgressIndicator())
          else if (methods.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'No active payment methods configured. Contact Shiromeda support.',
                ),
              ),
            )
          else
            ...methods.map((m) {
              final acctVal = m.accountNumber ?? m.shortCode ?? m.merchantId;
              final selected = _selectedMethodCode == m.code;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: context.palette.cardBackground,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: selected
                        ? context.palette.primaryGreen
                        : context.palette.border,
                    width: selected ? 1.8 : 1,
                  ),
                ),
                child: ListTile(
                  onTap: () {
                    _pendingAttemptKey = null;
                    setState(() => _selectedMethodCode = m.code);
                  },
                  leading: Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color: context.palette.primaryGreen,
                  ),
                  title: Text(
                    m.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    [
                      if (m.accountName != null && m.accountName!.isNotEmpty)
                        'Owner: ${m.accountName}',
                      if (acctVal != null && acctVal.isNotEmpty)
                        'Number: $acctVal',
                      if ((m.accountName == null || m.accountName!.isEmpty) &&
                          (acctVal == null || acctVal.isEmpty) &&
                          m.description != null)
                        m.description!,
                    ].join(' • '),
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  trailing: acctVal != null && acctVal.isNotEmpty
                      ? IconButton(
                          tooltip: 'Copy number',
                          icon: Icon(
                            Icons.copy_rounded,
                            size: 18,
                            color: context.palette.primaryGreen,
                          ),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: acctVal));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Copied $acctVal${m.accountName != null ? ' (${m.accountName})' : ''}',
                                ),
                              ),
                            );
                          },
                        )
                      : null,
                ),
              );
            }),

          if (selectedMethod != null) ...[
            const SizedBox(height: 6),
            _PaymentDetailsInstructionCard(
              method: selectedMethod,
              requestedAmount: double.tryParse(_amountCtrl.text.trim()) ?? 0,
              feeAmount: feeAmount,
              totalPayable: totalPayable,
            ),
          ],

          const SizedBox(height: 20),
          const Text(
            '2. Enter Amount Sent (ETB)',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _amountCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) {
              _pendingAttemptKey = null;
              setState(() {});
            },
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            decoration: InputDecoration(
              suffixText: 'ETB',
              helperText:
                  'Min ${Formatters.etb(minAmount)} • Max ${Formatters.etb(maxAmount)}',
              prefixIcon: const Icon(Icons.account_balance_wallet_outlined),
            ),
            validator: (v) => Validators.positiveAmount(
              v,
              label: 'Top-up amount',
              min: minAmount,
              max: maxAmount,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: presets
                .map(
                  (p) => ActionChip(
                    label: Text(Formatters.etb(p)),
                    onPressed: () {
                      _pendingAttemptKey = null;
                      setState(() => _amountCtrl.text = '$p');
                    },
                  ),
                )
                .toList(),
          ),

          const SizedBox(height: 22),
          const Text(
            '3. Upload Payment Screenshot',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          const SizedBox(height: 6),
          Text(
            'Pay the amount to the copied account, take a screenshot of your confirmation, and attach it below.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),

          if (_receiptFile != null)
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: ShiromedaColors.deepGreen),
              ),
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LocalMediaHelper.imagePreview(
                      _receiptFile!.path,
                      height: 210,
                      width: double.infinity,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton.icon(
                        onPressed: () => _pickReceipt(ImageSource.gallery),
                        icon: const Icon(Icons.swap_horiz_rounded),
                        label: const Text('Replace Screenshot'),
                      ),
                    ],
                  ),
                ],
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickReceipt(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Gallery'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickReceipt(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: const Text('Camera'),
                  ),
                ),
              ],
            ),

          if (wallet.isProcessing) ...[
            const SizedBox(height: 16),
            LinearProgressIndicator(
              value: wallet.uploadProgress > 0 && wallet.uploadProgress < 1
                  ? wallet.uploadProgress
                  : null,
              color: ShiromedaColors.deepGreen,
            ),
            const SizedBox(height: 8),
            Text(
              wallet.processingStage ?? 'Processing receipt...',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: ShiromedaColors.deepGreen,
              ),
            ),
          ],

          if (wallet.error != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.palette.errorSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                wallet.error!,
                style: TextStyle(color: context.palette.error),
              ),
            ),
          ],

          const SizedBox(height: 22),
          ElevatedButton.icon(
            onPressed: wallet.isProcessing ? null : _uploadAndAnalyze,
            icon: const Icon(Icons.document_scanner_outlined),
            label: const Text('Upload & Analyze Receipt'),
          ),
        ],
      ),
    );
  }

  Widget _buildOcrReviewStep(BuildContext context, WalletState wallet) {
    final req = _analyzedRequest!;
    final lowConfidence = req.ocrConfidence < 65 || req.ocrStatus == 'FAILED';

    return Form(
      key: _ocrConfirmKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: lowConfidence
                  ? context.palette.warningSoft
                  : context.palette.greenSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(
                  lowConfidence
                      ? Icons.warning_amber_rounded
                      : Icons.auto_awesome_outlined,
                  color: lowConfidence
                      ? context.palette.warning
                      : context.palette.primaryGreen,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    lowConfidence
                        ? 'OCR confidence is ${req.ocrConfidence.toStringAsFixed(0)}%. Please verify or type your Transaction ID carefully before submitting.'
                        : 'Receipt analyzed (${req.ocrConfidence.toStringAsFixed(0)}% confidence). Review extracted details and confirm to send for finance approval.',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: lowConfidence
                          ? context.palette.warning
                          : context.palette.primaryGreen,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('${req.providerName} Top-Up'),
                  Text(
                    Formatters.etb(req.requestedAmount),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: context.palette.primaryGreen,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _txRefCtrl,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              labelText: 'Transaction ID / Reference Number *',
              hintText: 'e.g. FT24350A91 or Telebirr Txn ID',
              prefixIcon: Icon(Icons.tag_rounded),
            ),
            validator: (v) {
              if (v == null || v.trim().length < 4) {
                return 'Enter the transaction reference shown on your receipt.';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _senderNameCtrl,
            decoration: const InputDecoration(
              labelText: 'Sender Name (Optional)',
              prefixIcon: Icon(Icons.person_outline),
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _senderPhoneCtrl,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Sender Phone (Optional)',
              prefixIcon: Icon(Icons.phone_outlined),
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _txDateCtrl,
            decoration: const InputDecoration(
              labelText: 'Payment Date (Optional)',
              hintText: 'YYYY-MM-DD',
              prefixIcon: Icon(Icons.calendar_today_outlined),
            ),
          ),

          if (wallet.isProcessing) ...[
            const SizedBox(height: 16),
            LinearProgressIndicator(color: context.palette.primaryGreen),
            const SizedBox(height: 8),
            Text(
              wallet.processingStage ?? 'Submitting for verification...',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: context.palette.primaryGreen,
              ),
            ),
          ],

          if (wallet.error != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.palette.errorSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                wallet.error!,
                style: TextStyle(color: context.palette.error),
              ),
            ),
          ],

          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: wallet.isProcessing ? null : _confirmAndSubmit,
            icon: const Icon(Icons.check_circle_outline),
            label: const Text('Confirm & Submit for Verification'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: wallet.isProcessing
                ? null
                : () async {
                    await _pickReceipt(ImageSource.gallery);
                    if (_receiptFile != null) {
                      await _uploadAndAnalyze();
                    }
                  },
            icon: const Icon(Icons.upload_file_outlined),
            label: const Text('Upload a Different Receipt'),
          ),
        ],
      ),
    );
  }
}

class _PaymentDetailsInstructionCard extends StatelessWidget {
  const _PaymentDetailsInstructionCard({
    required this.method,
    required this.requestedAmount,
    required this.feeAmount,
    required this.totalPayable,
  });

  final PaymentMethodModel method;
  final double requestedAmount;
  final double feeAmount;
  final double totalPayable;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final accountVal =
        method.accountNumber ?? method.shortCode ?? method.merchantId;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.isDark
            ? palette.elevatedSurface
            : ShiromedaColors.deepGreen,
        borderRadius: BorderRadius.circular(16),
        border: palette.isDark ? Border.all(color: palette.border) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.account_balance_wallet_rounded,
                color: ShiromedaColors.ethiopianGold,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Pay To ${method.name}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: ShiromedaColors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (method.accountName != null && method.accountName!.isNotEmpty)
            Text(
              'Owner Name: ${method.accountName}',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: ShiromedaColors.white,
              ),
            ),
          if (accountVal != null && accountVal.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: palette.isDark
                    ? palette.cardBackground
                    : ShiromedaColors.deepGreenDark,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Account / Phone Number',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.white70,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          accountVal,
                          style: const TextStyle(
                            fontSize: 18,
                            letterSpacing: 0.6,
                            fontWeight: FontWeight.w800,
                            color: ShiromedaColors.ethiopianGold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ShiromedaColors.ethiopianGold,
                      foregroundColor: ShiromedaColors.deepGreenDark,
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: accountVal));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Copied $accountVal${method.accountName != null ? ' (${method.accountName})' : ''}',
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: const Text('Copy'),
                  ),
                ],
              ),
            ),
          ],
          if (method.instructions != null && method.instructions!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              method.instructions!,
              style: const TextStyle(
                fontSize: 12,
                height: 1.4,
                color: Colors.white70,
              ),
            ),
          ],
          const Divider(height: 20, color: Colors.white24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Wallet Credit',
                style: TextStyle(fontSize: 12.5, color: Colors.white70),
              ),
              Text(
                Formatters.etb(requestedAmount),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: ShiromedaColors.white,
                ),
              ),
            ],
          ),
          if (feeAmount > 0) ...[
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Gateway Fee',
                  style: TextStyle(fontSize: 12.5, color: Colors.white70),
                ),
                Text(
                  Formatters.etb(feeAmount),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: ShiromedaColors.white,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total to Pay',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: ShiromedaColors.white,
                ),
              ),
              Text(
                Formatters.etb(totalPayable),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: ShiromedaColors.ethiopianGold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
