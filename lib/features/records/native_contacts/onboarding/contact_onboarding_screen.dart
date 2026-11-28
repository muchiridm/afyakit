import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'contact_onboarding_service.dart';

class ContactOnboardingScreen extends ConsumerWidget {
  const ContactOnboardingScreen({super.key, this.reviewTenant});
  final String? reviewTenant;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      title: Text(
        reviewTenant == null
            ? 'Dependant Contact onboarding'
            : 'Review Contact association',
      ),
    ),
    body: ref
        .watch(contactOnboardingServiceProvider)
        .when(
          skipLoadingOnRefresh: false,
          skipLoadingOnReload: false,
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) =>
              const Center(child: Text('Contact onboarding unavailable.')),
          data: (service) => ContactOnboardingPanel(
            key: ValueKey((service, reviewTenant)),
            service: service,
            reviewTenant: reviewTenant,
          ),
        ),
  );
}

class ContactOnboardingPanel extends StatefulWidget {
  const ContactOnboardingPanel({
    super.key,
    required this.service,
    this.reviewTenant,
  });
  final ContactOnboardingService service;
  final String? reviewTenant;
  @override
  State<ContactOnboardingPanel> createState() => _ContactOnboardingPanelState();
}

class _ContactOnboardingPanelState extends State<ContactOnboardingPanel> {
  final account = TextEditingController(),
      evidence = TextEditingController(),
      sponsors = TextEditingController(),
      destination = TextEditingController(),
      requestId = TextEditingController();
  Map<String, dynamic>? data;
  bool busy = false, accepted = false;
  String? error;
  int generation = 0;
  bool get review => widget.reviewTenant != null;
  @override
  void initState() {
    super.initState();
    if (!review) refresh();
  }

  @override
  void dispose() {
    generation++;
    for (final c in [account, evidence, sponsors, destination, requestId]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> run(Future<Map<String, dynamic>> Function() operation) async {
    final token = ++generation;
    setState(() {
      busy = true;
      error = null;
      data = null;
    });
    try {
      final result = await operation();
      if (!mounted || token != generation) return;
      setState(() => data = result);
    } catch (_) {
      if (mounted && token == generation) {
        setState(
          () => error =
              'Request unavailable. Refresh and verify your current account and application.',
        );
      }
    } finally {
      if (mounted && token == generation) setState(() => busy = false);
    }
  }

  Future<void> refresh() => run(widget.service.list);
  @override
  Widget build(BuildContext context) {
    final rows = (data?['requests'] as List? ?? []).whereType<Map>().toList();
    final actions = (data?['allowed_actions'] as List? ?? []);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Association approval is not operational. Evidence procedures and Contact directory authorization must be completed first.',
          ),
          if (error != null) Text(error!),
          if (review) ...[
            TextField(
              controller: destination,
              onChanged: (_) => setState(() => data = null),
              enabled: !busy,
              decoration: const InputDecoration(
                labelText: 'Destination application ID',
              ),
            ),
            TextField(
              controller: requestId,
              onChanged: (_) => setState(() => data = null),
              enabled: !busy,
              decoration: const InputDecoration(labelText: 'Request ID'),
            ),
            FilledButton(
              onPressed: busy
                  ? null
                  : () => run(
                      () => widget.service.review(
                        widget.reviewTenant!,
                        destination.text.trim(),
                        requestId.text.trim(),
                      ),
                    ),
              child: const Text('Load request'),
            ),
            if (data != null) ...[
              Text(
                'Status: ${data!['status']} · Revision: ${data!['revision']}',
              ),
              Text('Submitted locator: ${data!['account_number']}'),
              Text('Requester: ${data!['requester_uid']}'),
              Text('Restricted case reference: ${data!['evidence_reference']}'),
              Text(
                'Declared sponsors: ${(data!['sponsor_uids'] as List? ?? []).join(', ')}',
              ),
              Text('${data!['notice']}'),
              const Text(
                'No patient record or clinical evidence is shown. Approval remains disabled.',
              ),
              if (actions.contains('reject'))
                OutlinedButton(
                  onPressed: busy
                      ? null
                      : () {
                          final tenant = widget.reviewTenant!,
                              app = data!['destination_app_id'] as String,
                              id = data!['request_id'] as String,
                              revision = data!['revision'] as int;
                          run(() async {
                            await widget.service.reject(
                              tenant,
                              app,
                              id,
                              revision,
                            );
                            return widget.service.review(tenant, app, id);
                          });
                        },
                  child: const Text('Reject request'),
                ),
            ],
          ] else ...[
            Text('Destination: ${widget.service.appId}'),
            const Text(
              'Use the existing Contact account number. Do not create another person if the record already exists. Request submission does not confirm that a Contact exists.',
            ),
            TextButton(
              onPressed: busy ? null : refresh,
              child: const Text('Refresh requests'),
            ),
            if (data != null) ...[
              Text('${data!['notice']}'),
              TextField(
                controller: account,
                enabled: !busy,
                decoration: const InputDecoration(
                  labelText: 'Existing Contact account number',
                ),
              ),
              TextField(
                controller: evidence,
                enabled: !busy,
                decoration: const InputDecoration(
                  labelText:
                      'Restricted evidence case reference (no documents)',
                ),
              ),
              TextField(
                controller: sponsors,
                enabled: !busy,
                decoration: const InputDecoration(
                  labelText: 'Sponsor UIDs, comma separated (if any)',
                ),
              ),
              CheckboxListTile(
                value: accepted,
                onChanged: busy
                    ? null
                    : (v) => setState(() => accepted = v == true),
                title: const Text(
                  'I accept this destination-specific disclosure notice and request independent review.',
                ),
              ),
              FilledButton(
                onPressed: busy || !accepted || !actions.contains('submit')
                    ? null
                    : () {
                        final notice = data!['notice_version'] as String;
                        final previous = rows
                            .where(
                              (r) =>
                                  r['submitted_account_number'] ==
                                  account.text.trim(),
                            )
                            .firstOrNull;
                        run(() async {
                          await widget.service.submit(
                            account: account.text,
                            evidence: evidence.text,
                            notice: notice,
                            revision: previous?['revision'] as int? ?? 0,
                            sponsors: sponsors.text
                                .split(',')
                                .map((s) => s.trim())
                                .where((s) => s.isNotEmpty)
                                .toList(),
                          );
                          return widget.service.list();
                        });
                      },
                child: const Text('Request initial Contact association'),
              ),
              for (final row in rows)
                ListTile(
                  title: Text(
                    '${row['submitted_account_number']} · ${row['status']}',
                  ),
                  subtitle: Text(
                    'Request ${row['request_id']}\nRevision ${row['revision']} · Expires ${row['expires_at']}',
                  ),
                  trailing: (row['allowed_actions'] as List).contains('cancel')
                      ? TextButton(
                          onPressed: busy
                              ? null
                              : () => run(() async {
                                  await widget.service.cancel(
                                    row['request_id'] as String,
                                    row['revision'] as int,
                                  );
                                  return widget.service.list();
                                }),
                          child: const Text('Cancel'),
                        )
                      : null,
                ),
            ],
          ],
          if (busy) const LinearProgressIndicator(),
        ],
      ),
    );
  }
}
