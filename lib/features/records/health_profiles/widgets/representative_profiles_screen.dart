import 'representative_governance_screen.dart';
import '../../native_contacts/onboarding/contact_onboarding_screen.dart';
import 'representative_personal_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../profile_models.dart';
import '../profiles_service.dart';

final representativeProfilesProvider =
    FutureProvider.autoDispose<List<RepresentativeProfileSummary>>((ref) async {
      final service = await ref.watch(profilesServiceReadyProvider.future);
      return service.representedProfiles();
    });

class RepresentativeProfilesScreen extends ConsumerWidget {
  const RepresentativeProfilesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaries = ref.watch(representativeProfilesProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Representative grants'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const RepresentativeGovernanceScreen(),
              ),
            ),
            child: const Text('Manage authority'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const ContactOnboardingScreen(),
              ),
            ),
            child: const Text('Onboard dependant'),
          ),
          IconButton(
            onPressed: () => ref.invalidate(representativeProfilesProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: summaries.when(
        skipLoadingOnRefresh: false,
        skipLoadingOnReload: false,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) =>
            const Center(child: Text('Representative grants are unavailable.')),
        data: (rows) => ListView(
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Act only within the patient’s approved scope. Enrolment requires a destination-specific grant and explicit consent. Withdrawal is unavailable.',
              ),
            ),
            if (rows.isEmpty)
              const ListTile(title: Text('No active representative grants')),
            for (final row in rows)
              ListTile(
                onTap:
                    row.allowedActions.isEmpty && row.enrolmentActions.isEmpty
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              RepresentativePersonalScreen(grant: row),
                        ),
                      ),
                title: Text(row.fullName),
                subtitle: Text(
                  '${row.profileId} · Valid until ${row.validUntil.toLocal()}',
                ),
              ),
          ],
        ),
      ),
    );
  }
}
