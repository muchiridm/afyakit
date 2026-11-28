import 'package:afyakit/core/api/afyakit/routes/routes.dart';
import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:afyakit/app/providers/app_profile_providers.dart';
import 'package:afyakit/core/api/afyakit/client.dart';
import 'package:afyakit/features/clinical/prescriptions/prescriptions_providers.dart';
import 'package:afyakit/features/clinical/prescriptions/prescriptions_service.dart';
import 'package:afyakit/features/clinical/prescriptions/widgets/prescriptions_screen.dart';
import '../../documents/documents_service.dart';
import '../../documents/documents_panel.dart';
import '../../health_metrics/services/health_metrics_service.dart';
import '../../health_metrics/models/health_metric_entry.dart';
import '../../health_metrics/models/health_metric_type.dart';
import '../../health_metrics/widgets/health_metric_entry_dialog.dart';
import '../profile_models.dart';
import '../profiles_service.dart';

/// A separate provider scope and Navigator prevent representative data leaking into personal views.
class RepresentativePersonalScreen extends ConsumerWidget {
  const RepresentativePersonalScreen({super.key, required this.grant});
  final RepresentativeProfileSummary grant;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final base = ref.watch(profilesServiceReadyProvider);
    final appId = ref.watch(appIdProvider);
    return base.when(
      skipLoadingOnRefresh: false,
      skipLoadingOnReload: false,
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (_, _) => const Scaffold(
        body: Center(child: Text('Representative access unavailable.')),
      ),
      data: (service) => _Session(
        key: ValueKey((
          service,
          appId,
          grant.grantId,
          grant.revision,
          grant.profileId,
        )),
        base: service,
        appId: appId,
        grant: grant,
      ),
    );
  }
}

class _Session extends StatefulWidget {
  const _Session({
    super.key,
    required this.base,
    required this.appId,
    required this.grant,
  });
  final ProfilesService base;
  final String appId;
  final RepresentativeProfileSummary grant;
  @override
  State<_Session> createState() => _SessionState();
}

class _SessionState extends State<_Session> {
  bool valid = true;
  Timer? expiry;
  late final AfyaKitClient api;
  late final ProfilesService profiles;
  late final DocumentsService documents;
  late final PrescriptionsService prescriptions;
  late final HealthMetricsService metrics;
  bool current() =>
      mounted &&
      valid &&
      widget.base.isCurrent() &&
      DateTime.now().isBefore(widget.grant.validUntil);
  void deny() {
    valid = false;
    scheduleMicrotask(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void initState() {
    super.initState();
    final grant = widget.grant;
    api = AfyaKitClient(
      widget.base.api.dio,
      contextHeaders: {
        'x-representative-grant-id': grant.grantId,
        'x-representative-grant-revision': '${grant.revision}',
      },
      isContextCurrent: current,
      onContextDenied: deny,
    );
    profiles = ProfilesService(
      api: api,
      routes: widget.base.routes,
      isCurrent: current,
    );
    metrics = HealthMetricsService(
      api: api,
      routes: widget.base.routes,
      isCurrent: current,
    );
    documents = DocumentsService(
      api: api,
      routes: widget.base.routes,
      isCurrent: current,
      tenantId: widget.base.routes.tenantId,
      appId: widget.appId,
    );
    prescriptions = PrescriptionsService(
      api: api,
      routes: widget.base.routes,
      isCurrent: current,
      appId: widget.appId,
    );
    expiry = Timer(grant.validUntil.difference(DateTime.now()), deny);
  }

  @override
  void dispose() {
    valid = false;
    expiry?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('Representing ${widget.grant.fullName}')),
    body: !current()
        ? const Center(
            child: Text(
              'Representative access unavailable. Return to grants and refresh.',
            ),
          )
        : ProviderScope(
            overrides: [
              documentsServiceProvider.overrideWith((ref) async => documents),
              prescriptionsServiceProvider.overrideWithValue(prescriptions),
            ],
            child: Navigator(
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (_) => _Home(
                  grant: widget.grant,
                  profiles: profiles,
                  metrics: metrics,
                ),
              ),
            ),
          ),
  );
}

class _Home extends StatefulWidget {
  const _Home({
    required this.grant,
    required this.profiles,
    required this.metrics,
  });
  final RepresentativeProfileSummary grant;
  final ProfilesService profiles;
  final HealthMetricsService metrics;
  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  Future<Profile>? profile;
  bool allows(String action) => widget.grant.allowedActions.contains(action);
  @override
  void initState() {
    super.initState();
    if (allows('records.profile.read')) {
      profile = widget.profiles.get(widget.grant.profileId);
    }
  }

  bool enrolling = false;
  Future<void> enrol() async {
    setState(() => enrolling = true);
    try {
      final options = await widget.profiles.representativeEnrolmentOptions(widget.grant);
      if (!mounted || !widget.profiles.isCurrent()) return;
      if (!(options['allowed_actions'] as List).contains('records.profile.enrol')) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enrolment unavailable or already completed.')));
        return;
      }
      final accepted = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
        title: Text('Enrol in ${options['destination_app_id']}'),
        content: Text('Acting as representative. ${(options['consent'] as Map)['notice']}'),
        actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('I authorize enrolment'))],
      ));
      if (accepted != true || !mounted || !widget.profiles.isCurrent()) return;
      await widget.profiles.enrolRepresentedProfile(widget.grant, options);
      if (mounted && widget.profiles.isCurrent()) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enrolment completed. Return to grants and refresh available actions.')));
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enrolment unavailable. Refresh the grant and review consent again.')));
    } finally {
      if (mounted) setState(() => enrolling = false);
    }
  }

  Future<void> editContact() async {
    var phone = '', email = '';
    final values = await showDialog<Map<String, String>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Patient profile contact details'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Profile contact details only. This does not change login or verified identity.',
            ),
            TextField(
              onChanged: (value) => phone = value,
              decoration: const InputDecoration(labelText: 'Phone'),
            ),
            TextField(
              onChanged: (value) => email = value,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, {
              'phone': phone.trim(),
              'email': email.trim(),
            }),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (values == null || !mounted) return;
    try {
      await widget.profiles.api.putUri<Object?>(
        widget.profiles.routes.recordsProfileCreate().replace(
          path:
              '${widget.profiles.routes.recordsProfileCreate().path}/${widget.grant.profileId}',
        ),
        data: values,
      );
      if (mounted && allows('records.profile.read')) {
        setState(() => profile = widget.profiles.get(widget.grant.profileId));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Contact update unavailable.')),
        );
      }
    }
  }

  void open(Widget screen) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => screen));
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      const Text(
        'Representative context. Your entries are attributed to you, not to the patient.',
      ),
      if (widget.grant.enrolmentActions.contains('records.profile.enrol'))
        FilledButton(onPressed: enrolling ? null : enrol, child: const Text('Review application enrolment')),
      if (profile != null)
        FutureBuilder<Profile>(
          future: profile,
          builder: (_, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const LinearProgressIndicator();
            }
            if (!snapshot.hasData) {
              return const Text('Profile information unavailable.');
            }
            final p = snapshot.requireData;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.fullName),
                Text('Phone: ${p.phone ?? 'Not recorded'}'),
                Text('Email: ${p.email ?? 'Not recorded'}'),
                const Text(
                  'Personal history is unavailable where original timing cannot be established. This does not mean the patient has no history.',
                ),
              ],
            );
          },
        ),
      if (allows('records.profile.demographics.update'))
        TextButton(
          onPressed: editContact,
          child: const Text('Edit profile phone/email'),
        ),
      if (allows('clinical.metric.read') || allows('clinical.metric.create'))
        TextButton(
          onPressed: () =>
              open(_Measurements(grant: widget.grant, service: widget.metrics)),
          child: const Text('Wellness measurements'),
        ),
      if (allows('clinical.prescription.read') ||
          allows('clinical.prescription.upload'))
        TextButton(
          onPressed: () => open(
            PrescriptionsScreen(
              profileId: widget.grant.profileId,
              initialProfile: Profile(
                profileId: widget.grant.profileId,
                fullName: widget.grant.fullName,
                isActive: true,
              ),
            ),
          ),
          child: const Text('Prescriptions'),
        ),
      if (allows('records.document.read') || allows('records.document.upload'))
        TextButton(
          onPressed: () => open(
            Scaffold(
              appBar: AppBar(title: const Text('Personal documents')),
              body: SingleChildScrollView(
                child: DocumentsPanel(
                  profileId: widget.grant.profileId,
                  showRecords: allows('records.document.read'),
                  allowedDocumentTypes: widget.grant.allowedDocumentTypes,
                  showUploadActions:
                      allows('records.document.upload') &&
                      widget.grant.allowedDocumentTypes.isNotEmpty,
                ),
              ),
            ),
          ),
          child: const Text('Personal documents'),
        ),
    ],
  );
}

class _Measurements extends StatefulWidget {
  const _Measurements({required this.grant, required this.service});
  final RepresentativeProfileSummary grant;
  final HealthMetricsService service;
  @override
  State<_Measurements> createState() => _MeasurementsState();
}

class _MeasurementsState extends State<_Measurements> {
  Future<List<HealthMetricEntry>>? records;
  HealthMetricType type = HealthMetricType.weight;
  void refresh() {
    records = widget.grant.allowedActions.contains('clinical.metric.read')
        ? widget.service.listMetrics(profileId: widget.grant.profileId)
        : Future.value([]);
  }

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<String?> reason() async {
    var reasonText = '';
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reason for correction or archive'),
        content: TextField(onChanged: (value) => reasonText = value),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (reasonText.trim().isNotEmpty) {
                Navigator.pop(context, reasonText.trim());
              }
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    );
  }

  Future<void> change({HealthMetricEntry? entry, bool archive = false}) async {
    try {
      if (archive) {
        final why = await reason();
        if (why == null || !mounted) return;
        await widget.service.deleteMetric(
          profileId: widget.grant.profileId,
          metricId: entry!.metricId,
          expectedRevision: entry.revision!,
          reason: why,
        );
      } else {
        final input = await HealthMetricEntryDialog.show(
          context,
          profileId: widget.grant.profileId,
          patientName: widget.grant.fullName,
          type: entry?.type ?? type,
        );
        if (input == null || !mounted) return;
        if (entry == null) {
          await widget.service.createMetric(input);
        } else {
          final why = await reason();
          if (why == null || !mounted) return;
          await widget.service.updateMetric(
            profileId: widget.grant.profileId,
            metricId: entry.metricId,
            input: HealthMetricUpdateInput(
              expectedRevision: entry.revision!,
              reason: why,
              primaryValue: input.primaryValue,
              secondaryValue: input.secondaryValue,
              recordedAt: input.recordedAt,
              notes: input.notes,
              context: input.context,
            ),
          );
        }
      }
      if (mounted) setState(refresh);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Measurement action unavailable. Refresh access before retrying.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Representative wellness measurements')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'New entries and corrections are representative-reported, not professional evidence.',
        ),
        if (widget.grant.allowedActions.contains('clinical.metric.create')) ...[
          DropdownButton<HealthMetricType>(
            value: type,
            items: HealthMetricType.values
                .map((t) => DropdownMenuItem(value: t, child: Text(t.label)))
                .toList(),
            onChanged: (value) {
              if (value != null) setState(() => type = value);
            },
          ),
          FilledButton(
            onPressed: () => change(),
            child: const Text('Record measurement'),
          ),
        ],
        FutureBuilder<List<HealthMetricEntry>>(
          future: records,
          builder: (_, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const LinearProgressIndicator();
            }
            if (!snapshot.hasData) {
              return const Text('Measurements unavailable.');
            }
            return Column(
              children: snapshot.requireData
                  .map(
                    (entry) => ListTile(
                      title: Text('${entry.type.label}: ${entry.displayValue}'),
                      subtitle: Text(
                        '${entry.recordedAt} · ${entry.entryPurpose == 'representative_tracking' ? 'Representative-reported' : 'Personal tracking'} · actor ${entry.recordedByUid ?? 'unavailable'}',
                      ),
                      trailing: Wrap(
                        children: [
                          if (entry.canUpdate)
                            IconButton(
                              tooltip: 'Correct own measurement',
                              icon: const Icon(Icons.edit),
                              onPressed: () => change(entry: entry),
                            ),
                          if (entry.canArchive)
                            IconButton(
                              tooltip: 'Archive own measurement',
                              icon: const Icon(Icons.archive),
                              onPressed: () =>
                                  change(entry: entry, archive: true),
                            ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            );
          },
        ),
      ],
    ),
  );
}
