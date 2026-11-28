import 'package:afyakit/features/records/native_contacts/native_contact.dart';
import 'package:afyakit/features/records/native_contacts/native_contacts_controller.dart';
import 'package:afyakit/features/records/native_contacts/native_contacts_service.dart';
import 'package:afyakit/features/records/native_contacts/widgets/contact_linked_profiles_screen.dart';
import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:afyakit/core/api/afyakit/client.dart';
import 'package:afyakit/core/api/afyakit/routes/routes.dart';
import 'package:afyakit/features/records/health_profiles/profile_models.dart';
import 'package:afyakit/features/records/health_profiles/profiles_service.dart';
import 'package:afyakit/features/records/health_profiles/profiles_controller.dart';
import 'package:afyakit/features/records/health_profiles/widgets/representative_profiles_screen.dart';

void main() {
  testWidgets('canonical and unclassified links cannot be edited or unlinked', (
    tester,
  ) async {
    const account = 'AC-ABC234';
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          contactLinkedProfilesProvider(account).overrideWith(
            (ref) async => const [
              Profile(
                profileId: 'self',
                fullName: 'Self',
                isActive: true,
                relationship: ProfileContactRelationship.self,
              ),
              Profile(
                profileId: 'unknown',
                fullName: 'Unclassified',
                isActive: true,
              ),
            ],
          ),
          nativeContactsControllerProvider.overrideWith(
            (ref) => NativeContactsController(
              Completer<NativeContactsService>().future,
              () {},
              () {},
            ),
          ),
        ],
        child: const MaterialApp(
          home: ContactLinkedProfilesScreen(
            contact: NativeContact(
              accountNumber: account,
              entityType: 'person',
              contactType: 'customer',
              status: 'active',
              appIds: ['afyatracker'],
              firstName: 'Synthetic',
              lastName: 'Person',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final tooltip in ['Edit relationship', 'Unlink']) {
      final buttons = tester.widgetList<IconButton>(
        find.byWidgetPredicate((w) => w is IconButton && w.tooltip == tooltip),
      );
      expect(buttons, hasLength(2));
      expect(buttons.every((button) => button.onPressed == null), true);
    }
  });
  testWidgets('representative discovery never opens clinical records', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          representativeProfilesProvider.overrideWith(
            (ref) async => [
              RepresentativeProfileSummary(
                profileId: 'synthetic',
                fullName: 'Synthetic Child',
                validUntil: DateTime.utc(2030),
              ),
            ],
          ),
        ],
        child: const MaterialApp(home: RepresentativeProfilesScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Synthetic Child'), findsOneWidget);
    expect(find.text('Open My Profile'), findsNothing);
    expect(
      tester
          .widget<ListTile>(find.widgetWithText(ListTile, 'Synthetic Child'))
          .onTap,
      isNull,
    );
  });
  test('representative response is fenced against context changes', () async {
    var current = true;
    final requested = Completer<void>(), release = Completer<void>();
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (r, h) async {
          expect(r.uri.path.endsWith('/representative-grants'), true);
          requested.complete();
          await release.future;
          h.resolve(
            Response(
              requestOptions: r,
              statusCode: 200,
              data: {'profiles': []},
            ),
          );
        },
      ),
    );
    final service = ProfilesService(
      api: AfyaKitClient(dio),
      routes: AfyaKitRoutes('demo'),
      isCurrent: () => current,
    );
    final pending = service.representedProfiles();
    await requested.future;
    current = false;
    final denied = expectLater(pending, throwsStateError);
    release.complete();
    await denied;
  });
  test(
    'member controller rejects label-only dependent creation before network access',
    () async {
      final service = ProfilesService(
        api: AfyaKitClient(Dio()),
        routes: AfyaKitRoutes('demo'),
        isCurrent: () => true,
      );
      final controller = ProfilesController(
        () => service,
        fixedAccountNumber: 'AC-ABC234',
        memberMode: true,
      );
      await expectLater(
        controller.create(
          const ProfileUpsertInput(
            fullName: 'Synthetic Child',
            relationship: ProfileContactRelationship.child,
          ),
        ),
        throwsStateError,
      );
      controller.dispose();
    },
  );
}
