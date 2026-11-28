import 'package:material_ui/material_ui.dart';

typedef ClaimRequest =
    Future<Map<String, dynamic>> Function(
      String action, {
      int revision,
      String? accountNumber,
    });

class IdentityClaimStep extends StatefulWidget {
  const IdentityClaimStep({
    super.key,
    required this.request,
    required this.registerNew,
    required this.reauthenticate,
  });
  final ClaimRequest request;
  final Future<void> Function() registerNew;
  final VoidCallback reauthenticate;
  @override
  State<IdentityClaimStep> createState() => _IdentityClaimStepState();
}

class _IdentityClaimStepState extends State<IdentityClaimStep> {
  Map<String, dynamic>? claim;
  String? error;
  bool busy = false, accepted = false;
  final account = TextEditingController();
  int generation = 0;
  @override
  void initState() {
    super.initState();
    refresh();
  }

  @override
  void dispose() {
    generation++;
    account.dispose();
    super.dispose();
  }

  Future<void> refresh() => run(() async {
    claim = await widget.request('get');
  });
  Future<void> run(Future<void> Function() operation) async {
    final token = ++generation;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await operation();
    } catch (_) {
      if (mounted && token == generation) {
        error =
            'Request unavailable. Refresh status or sign in by phone again. Verification approval is not operational yet.';
      }
    } finally {
      if (mounted && token == generation) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = claim?['status'];
    final current = ['pending', 'approved', 'expired'].contains(status);
    final revision = claim?['revision'] as int? ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Existing-record claims require independent verification. An account number identifies a record; it does not prove ownership. No membership or profile access is granted by submitting a claim.',
        ),
        const Text(
          'Verification approval is not operational yet. Do not create a new person to bypass a pending claim.',
        ),
        if (error != null) Text(error!),
        if (claim != null) Text('Claim status: $status'),
        TextButton(
          onPressed: busy ? null : refresh,
          child: const Text('Refresh claim status'),
        ),
        TextButton(
          onPressed: busy ? null : widget.reauthenticate,
          child: const Text('Sign in by phone again'),
        ),
        if (current)
          TextButton(
            onPressed: busy
                ? null
                : () => run(() async {
                    await widget.request('cancel', revision: revision);
                    claim = await widget.request('get');
                  }),
            child: const Text('Cancel existing-record claim'),
          ),
        if (status == 'approved')
          const Text(
            'Binding is unavailable until verification operations are approved.',
          ),
        if (claim != null && !current && status != 'bound') ...[
          TextField(
            controller: account,
            decoration: const InputDecoration(
              labelText: 'Existing account number',
            ),
          ),
          CheckboxListTile(
            value: accepted,
            onChanged: busy
                ? null
                : (value) => setState(() => accepted = value == true),
            title: const Text(
              'I am claiming my own existing identity and agree to independent verification. This is not account recovery.',
            ),
          ),
          FilledButton(
            onPressed: busy || !accepted
                ? null
                : () => run(() async {
                    await widget.request(
                      'submit',
                      revision: revision,
                      accountNumber: account.text.trim(),
                    );
                    claim = await widget.request('get');
                  }),
            child: const Text('Submit existing-record claim'),
          ),
          OutlinedButton(
            onPressed: busy
                ? null
                : () => run(() async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Register a new person?'),
                        content: const Text(
                          'Continue only if you are not claiming an existing patient identity. This creates a new canonical Contact and application membership.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Cancel'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('Register new person'),
                          ),
                        ],
                      ),
                    );
                    if (confirmed == true && mounted) {
                      await widget.registerNew();
                    }
                  }),
            child: const Text('Register as a new person'),
          ),
        ],
        if (busy) const LinearProgressIndicator(),
      ],
    );
  }
}
