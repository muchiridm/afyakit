import 'package:afyakit/core/api/afyakit/client.dart';
import 'package:afyakit/core/api/afyakit/routes/routes.dart';
import 'package:afyakit/features/hq/tenants/contacts/hq_tenant_contacts_screen.dart';
import 'package:afyakit/features/hq/tenants/contacts/hq_tenant_contacts_service.dart';
import 'package:afyakit/features/records/native_contacts/onboarding/contact_onboarding_service.dart';
import 'package:afyakit/features/records/health_profiles/widgets/representative_governance_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('transition review is a normal HQ action, not a lifecycle-dialog action', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dio = Dio();
    dio.interceptors.add(InterceptorsWrapper(onRequest: (r, h) {
      expect(r.method, 'GET');
      h.resolve(Response(requestOptions: r, data: {'contacts': [{
        'account_number': 'AC-ABC234', 'display_name': 'Synthetic person',
        'status': 'active', 'app_ids': ['app'], 'auth_linked': false,
      }]}));
    }));
    await tester.pumpWidget(ProviderScope(overrides: [
      hqTenantContactsServiceProvider.overrideWith((ref) async => HqTenantContactsService(dio, AfyaKitRoutes('hq'))),
      contactOnboardingServiceProvider.overrideWith((ref) async => ContactOnboardingService(AfyaKitClient(dio), AfyaKitRoutes('hq'), 'hq', isCurrent: () => true)),
    ], child: const MaterialApp(home: HqTenantContactsScreen(tenantId: 'destination'))));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Review transition')), findsOneWidget);
    await tester.tap(find.text('Review transition'));
    await tester.pumpAndSettle();
    expect(tester.widget<RepresentativeGovernanceScreen>(find.byType(RepresentativeGovernanceScreen)).reviewTenant, 'destination');
    expect(find.byType(AlertDialog), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.descendant(of: find.byType(AlertDialog), matching: find.text('Review transition')), findsNothing);
    await tester.tap(find.widgetWithText(TextButton, 'Cancel').last);
    await tester.pumpAndSettle();
  });
}
