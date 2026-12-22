import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/shiromeda_colors.dart';
import '../../core/utils/validators.dart';
import '../../models/support_model.dart';
import '../../providers/core_providers.dart';

class SupportScreen extends ConsumerStatefulWidget {
  const SupportScreen({super.key});

  @override
  ConsumerState<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends ConsumerState<SupportScreen> {
  SupportConfig _config = const SupportConfig();
  bool _loadingConfig = true;
  bool _submittingTicket = false;

  final _formKey = GlobalKey<FormState>();
  final _subjectCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  String _category = 'Wallet & Payment Help';

  static const _categories = [
    'Wallet & Payment Help',
    'Product Posting Help',
    'Account Help',
    'Privacy & Security Help',
    'Order Issue',
  ];

  @override
  void initState() {
    super.initState();
    _loadConfig();
  }

  Future<void> _loadConfig() async {
    final config =
        await ref.read(supportRepositoryProvider).fetchSupportConfig();
    if (!mounted) return;
    setState(() {
      _config = config;
      _loadingConfig = false;
    });
  }

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _descCtrl.dispose();
    _refCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitTicket() async {
    if (_submittingTicket || !_formKey.currentState!.validate()) return;
    setState(() => _submittingTicket = true);

    try {
      final msg = await ref.read(supportRepositoryProvider).submitTicket(
            category: _category,
            subject: _subjectCtrl.text,
            description: _descCtrl.text,
            referenceId: _refCtrl.text,
          );
      if (!mounted) return;
      _subjectCtrl.clear();
      _descCtrl.clear();
      _refCtrl.clear();
      setState(() => _submittingTicket = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: ShiromedaColors.deepGreen,
          content: Text(
            msg ?? 'Your support request has been submitted.',
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _submittingTicket = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Help & Customer Support')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Contact Support',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          if (_loadingConfig)
            const LinearProgressIndicator(color: ShiromedaColors.ethiopianGold)
          else
            Card(
              child: Column(
                children: [
                  for (var i = 0; i < _config.channels.length; i++) ...[
                    if (i > 0) const Divider(),
                    ListTile(
                      leading: Icon(
                        _config.channels[i].type == 'phone'
                            ? Icons.call_outlined
                            : Icons.email_outlined,
                        color: ShiromedaColors.deepGreen,
                      ),
                      title: Text(
                        _config.channels[i].label,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(_config.channels[i].value),
                      trailing: _config.channels[i].actionUrl != null
                          ? const Icon(Icons.open_in_new_rounded, size: 18)
                          : null,
                      onTap: _config.channels[i].actionUrl != null
                          ? () => launchUrl(
                                Uri.parse(_config.channels[i].actionUrl!),
                              )
                          : null,
                    ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 22),
          Text(
            'Frequently Asked Questions',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          ..._config.faqs.map(
            (faq) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(horizontal: 16),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  title: Text(
                    faq.question,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: Text(
                    faq.category,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: ShiromedaColors.deepGreen,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        faq.answer,
                        style: const TextStyle(height: 1.45),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 22),
          Text(
            'Report a Problem',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      decoration: const InputDecoration(labelText: 'Topic'),
                      items: _categories
                          .map(
                            (c) => DropdownMenuItem(value: c, child: Text(c)),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _category = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _subjectCtrl,
                      decoration: const InputDecoration(labelText: 'Subject'),
                      validator: (v) => Validators.requiredField(v, 'Subject'),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _refCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Order / Transaction Reference (Optional)',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _descCtrl,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Describe your issue',
                        alignLabelWithHint: true,
                      ),
                      validator: (v) =>
                          Validators.requiredField(v, 'Description'),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _submittingTicket ? null : _submitTicket,
                      child: _submittingTicket
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: ShiromedaColors.white,
                              ),
                            )
                          : const Text('Submit Support Request'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
