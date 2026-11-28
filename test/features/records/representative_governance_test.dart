import 'dart:async';
import 'package:afyakit/core/api/afyakit/client.dart';
import 'package:afyakit/core/api/afyakit/routes/routes.dart';
import 'package:afyakit/features/records/native_contacts/onboarding/contact_onboarding_service.dart';
import 'package:afyakit/features/records/health_profiles/widgets/representative_governance_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('minimal management uses backend actions and exact revision', (tester) async {
    final dio = Dio();
    var revoked = false;
    dio.interceptors.add(InterceptorsWrapper(onRequest: (r, h) {
      if (r.method == 'POST') {
        expect(r.path, endsWith('/auth/representative-governance/app/grant/revoke'));
        expect(r.data['revision'], 7);
        revoked = true;
      }
      h.resolve(Response(requestOptions: r, data: {
        'transition': {'status': 'continued_restriction', 'revision': 2},
        'grants': [{'grant_id': 'grant', 'app_id': 'app', 'revision': 7, 'status': revoked ? 'revoked' : 'suspended', 'relationship_to_actor': 'patient', 'allowed_actions': revoked ? [] : ['revoke']}],
      }));
    }));
    final service = ContactOnboardingService(AfyaKitClient(dio), AfyaKitRoutes('demo'), 'app', isCurrent: () => true);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: RepresentativeGovernancePanel(service: service))));
    await tester.pumpAndSettle();
    expect(find.text('Transition: continued_restriction'), findsOneWidget);
    expect(find.text('Reactivate'), findsNothing);
    await tester.tap(find.text('Revoke'));
    await tester.pumpAndSettle();
    expect(revoked, false);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(revoked, true);
    expect(find.text('Revoke'), findsNothing);
  });
  test('management rejects stale context without returning response', () async {
    final dio = Dio(), pending = Completer<void>();
    var current = true;
    dio.interceptors.add(InterceptorsWrapper(onRequest: (r, h) async {
      await pending.future;
      h.resolve(Response(requestOptions: r, data: {'grants': []}));
    }));
    final service = ContactOnboardingService(AfyaKitClient(dio), AfyaKitRoutes('demo'), 'app', isCurrent: () => current);
    final result = service.governance();
    final check = expectLater(result, throwsStateError);
    current = false; pending.complete(); await check;
  });
  testWidgets('review never offers release of fresh authority', (tester) async {
    final service = ContactOnboardingService(AfyaKitClient(Dio()), AfyaKitRoutes('demo'), 'app', isCurrent: () => true);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: RepresentativeGovernancePanel(service: service, reviewTenant: 'demo'))));
    expect(find.textContaining('Fresh representative authority remains unavailable'), findsOneWidget);
    expect(find.text('Approve'), findsNothing);
    expect(find.text('Reactivate'), findsNothing);
  });
}
