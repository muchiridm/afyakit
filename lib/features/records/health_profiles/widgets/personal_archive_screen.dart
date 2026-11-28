import 'package:afyakit/core/api/afyakit/routes/routes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:afyakit/app/providers/app_profile_providers.dart';
import 'package:afyakit/core/api/afyakit/client.dart';
import 'package:afyakit/core/files/private_file.dart';
import 'package:afyakit/core/files/private_file_dialog.dart';
import '../profiles_service.dart';

class PersonalArchiveScreen extends ConsumerWidget {
  const PersonalArchiveScreen({super.key, required this.profileId});
  final String profileId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.watch(profilesServiceReadyProvider);
    final app = ref.watch(appIdProvider);
    return service.when(
      skipLoadingOnRefresh: false, skipLoadingOnReload: false,
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (_, _) => const Scaffold(body: Center(child: Text('Personal archive unavailable.'))),
      data: (base) => _Archive(key: ValueKey((base, app, profileId)), base: base, profileId: profileId),
    );
  }
}
class _Archive extends StatefulWidget {
  const _Archive({super.key, required this.base, required this.profileId});
  final ProfilesService base;
  final String profileId;
  @override
  State<_Archive> createState() => _ArchiveState();
}
class _ArchiveState extends State<_Archive> {
  bool valid = true;
  late final AfyaKitClient api;
  late final Uri uri;
  late Future<Map<String, dynamic>> records;
  bool current() => mounted && valid && widget.base.isCurrent();
  @override
  void initState() {
    super.initState();
    api = AfyaKitClient(widget.base.api.dio, isContextCurrent: current, onContextDenied: () {
      valid = false;
      Future.microtask(() { if (mounted) setState(() {}); });
    });
    final base = widget.base.routes.recordsProfileCreate();
    uri = base.replace(path: '${base.path}/personal-archive/${widget.profileId}');
    records = load();
  }
  Future<Map<String, dynamic>> load() async {
    final result = await api.getUri<Object?>(uri);
    if (!current()) throw StateError('Archive context changed');
    return Map<String, dynamic>.from(result.data as Map);
  }
  @override
  void dispose() { valid = false; super.dispose(); }
  Future<void> download(String kind, Map row) async {
    try {
      final id = row[kind == 'prescriptions' ? 'prescription_id' : 'document_id'];
      final file = await downloadPrivateFile(api, uri.replace(path: '${uri.path}/$kind/$id/download'),
        row['file_name'] as String, current);
      if (!mounted || !current()) return;
      await showPrivateFile(context, file);
    } catch (_) {
      if (mounted && current()) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('File unavailable; authorization or integrity verification is required.')));
    }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('My personal archive')),
    body: !current() ? const Center(child: Text('Personal archive unavailable.')) : FutureBuilder<Map<String, dynamic>>(
      future: records,
      builder: (_, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (!snapshot.hasData) return const Center(child: Text('Personal archive unavailable.'));
        final data = snapshot.requireData;
        if (!(data['allowed_actions'] as List? ?? []).contains('read')) return const Center(child: Text('Personal archive unavailable.'));
        return ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Read-only records from this application. Viewing does not restore profile enrolment. Restricted records are not included.'),
          for (final raw in data['metrics'] as List? ?? [])
            if ((raw['allowed_actions'] as List? ?? []).contains('read'))
              ListTile(title: Text('${raw['type']}: ${raw['primary_value']}'), subtitle: Text('${raw['recorded_at']}')),
          for (final kind in ['prescriptions', 'documents'])
            for (final raw in data[kind] as List? ?? [])
              if ((raw['allowed_actions'] as List? ?? []).contains('read'))
                ListTile(title: Text('${raw['file_name']}'), subtitle: Text(kind == 'documents' ? 'Personal document' : 'Prescription'),
                  trailing: const Icon(Icons.download), onTap: () => download(kind, raw as Map)),
        ]);
      },
    ),
  );
}
