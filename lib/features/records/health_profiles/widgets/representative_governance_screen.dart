import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../native_contacts/onboarding/contact_onboarding_service.dart';

class RepresentativeGovernanceScreen extends ConsumerWidget {
  const RepresentativeGovernanceScreen({super.key, this.reviewTenant});
  final String? reviewTenant;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Representative authority management')),
    body: ref
        .watch(contactOnboardingServiceProvider)
        .when(
          skipLoadingOnReload: false,
          skipLoadingOnRefresh: false,
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => const Text('Authority management unavailable'),
          data: (service) => RepresentativeGovernancePanel(
            key: ValueKey((service, reviewTenant)),
            service: service,
            reviewTenant: reviewTenant,
          ),
        ),
  );
}

class RepresentativeGovernancePanel extends StatefulWidget {
  const RepresentativeGovernancePanel({
    super.key,
    required this.service,
    this.reviewTenant,
  });
  final ContactOnboardingService service;
  final String? reviewTenant;
  @override
  State<RepresentativeGovernancePanel> createState() => _GovernanceState();
}

class _GovernanceState extends State<RepresentativeGovernancePanel> {
  final account = TextEditingController(), evidence = TextEditingController();
  Map<String, dynamic>? data;
  String? error;
  bool busy = false, attested = false;
  int generation = 0;
  @override
  void initState() {
    super.initState();
    if (widget.reviewTenant == null) refresh();
  }

  @override
  void dispose() {
    generation++;
    account.dispose();
    evidence.dispose();
    super.dispose();
  }

  Future<void> run(Future<Map<String, dynamic>> Function() action) async {
    final version = ++generation;
    setState(() {
      busy = true;
      data = null;
      error = null;
    });
    try {
      final result = await action();
      if (mounted && generation == version) setState(() => data = result);
    } catch (_) {
      if (mounted && generation == version) {
        setState(
          () => error =
              'Authority management unavailable. Refresh before trying again.',
        );
      }
    } finally {
      if (mounted && generation == version) setState(() => busy = false);
    }
  }

  Future<void> refresh() => run(widget.service.governance);
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      const Text(
        'Revocation does not remove patient records or application associations. Suspended grants are never automatically restored.',
      ),
      if (error != null) Text(error!),
      if (widget.reviewTenant != null) ...[
        const Text(
          'Fresh representative authority remains unavailable pending approved evidence and legal-capacity procedures.',
        ),
        TextField(
          controller: account,
          enabled: !busy,
          onChanged: (_) => setState(() {
            data = null;
            attested = false;
          }),
          decoration: const InputDecoration(
            labelText: 'Existing Contact account number',
          ),
        ),
        FilledButton(
          onPressed: busy
              ? null
              : () => run(
                  () => widget.service.transition(
                    widget.reviewTenant!,
                    account.text.trim(),
                  ),
                ),
          child: const Text('Load transition'),
        ),
        if (data != null) ...[
          Text('Status: ${data!['status']} · Revision ${data!['revision']}'),
          TextField(
            controller: evidence,
            enabled: !busy,
            decoration: const InputDecoration(
              labelText: 'Restricted evidence reference',
            ),
          ),
          CheckboxListTile(
            value: attested,
            onChanged: busy
                ? null
                : (v) => setState(() => attested = v == true),
            title: const Text(
              'I independently reviewed the supporting authority and have no patient, representative, sponsor or evidence-submitter conflict.',
            ),
          ),
          if ((data!['allowed_actions'] as List? ?? []).contains(
            'continue_restriction',
          ))
            FilledButton(
              onPressed: busy || !attested
                  ? null
                  : () {
                      final decision = Map<String, dynamic>.from(data!),
                          target = account.text.trim();
                      run(() async {
                        await widget.service.continueRestriction(
                          widget.reviewTenant!,
                          target,
                          decision,
                          evidence.text.trim(),
                        );
                        return widget.service.transition(
                          widget.reviewTenant!,
                          target,
                        );
                      });
                    },
              child: const Text('Continue restriction'),
            ),
        ],
      ] else ...[
        TextButton(
          onPressed: busy ? null : refresh,
          child: const Text('Refresh authority'),
        ),
        if (data?['transition'] != null)
          Text('Transition: ${data!['transition']['status']}'),
        for (final row in (data?['grants'] as List? ?? []).whereType<Map>())
          ListTile(
            title: Text('${row['app_id']} · ${row['status']}'),
            subtitle: Text('Grant ${row['grant_id']}'),
            trailing: (row['allowed_actions'] as List? ?? []).contains('revoke')
                ? TextButton(
                    onPressed: busy
                        ? null
                        : () async {
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (context) => AlertDialog(
                                title: Text(
                                  row['relationship_to_actor'] == 'patient'
                                      ? 'Revoke representative authority?'
                                      : 'Relinquish representative authority?',
                                ),
                                content: const Text(
                                  'This grant cannot be reactivated.',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(context, false),
                                    child: const Text('Cancel'),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(context, true),
                                    child: const Text('Confirm'),
                                  ),
                                ],
                              ),
                            );
                            if (!mounted || confirmed != true) return;
                            await run(() async {
                              await widget.service.revokeManagedGrant(
                                Map<String, dynamic>.from(row),
                              );
                              return widget.service.governance();
                            });
                          },
                    child: Text(
                      row['relationship_to_actor'] == 'patient'
                          ? 'Revoke'
                          : 'Relinquish',
                    ),
                  )
                : null,
          ),
      ],
      if (busy) const LinearProgressIndicator(),
    ],
  );
}
