import 'dart:async';
import 'package:afyakit/core/api/afyakit/client.dart';
import 'package:afyakit/core/api/afyakit/routes/routes.dart';
import 'package:afyakit/features/records/native_contacts/onboarding/contact_onboarding_service.dart';
import 'package:afyakit/features/records/native_contacts/onboarding/contact_onboarding_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Map<String, dynamic> listing() => {
    'destination_app_id': 'app',
    'notice': 'SYNTHETIC DISCLOSURE NOTICE',
    'notice_version': 'dependant-contact-association-v1',
    'allowed_actions': ['submit'],
    'requests': [],
  };
  test(
    'service uses destination scope and rejects stale authorization-context responses',
    () async {
      final dio = Dio();
      var current = true;
      final pending = Completer<void>();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, handler) async {
            expect(
              request.path,
              contains('/records/contacts/onboarding-requests'),
            );
            if (request.method == 'POST') {
              expect(request.data['destination_app_id'], 'app');
              expect(request.data['accepted'], true);
              expect(request.data.containsKey('auth_uid'), false);
            }
            await pending.future;
            handler.resolve(
              Response(
                requestOptions: request,
                statusCode: 200,
                data: listing(),
              ),
            );
          },
        ),
      );
      final service = ContactOnboardingService(
        AfyaKitClient(dio),
        AfyaKitRoutes('demo'),
        'app',
        isCurrent: () => current,
      );
      final future = service.submit(
        account: 'AC-ABC234',
        evidence: 'CASE',
        notice: 'dependant-contact-association-v1',
      );
      final rejection = expectLater(future, throwsStateError);
      current = false;
      pending.complete();
      await rejection;
    },
  );
  testWidgets(
    'request needs explicit notice acceptance and never offers new-person creation',
    (tester) async {
      final dio = Dio();
      var submissions = 0;
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (r, h) {
            if (r.method == 'POST') {
              submissions++;
              expect(r.data['account_number'], 'AC-ABC234');
              expect(
                r.data['notice_version'],
                'dependant-contact-association-v1',
              );
            }
            h.resolve(
              Response(requestOptions: r, statusCode: 200, data: listing()),
            );
          },
        ),
      );
      final service = ContactOnboardingService(
        AfyaKitClient(dio),
        AfyaKitRoutes('demo'),
        'app',
        isCurrent: () => true,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ContactOnboardingPanel(service: service)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('SYNTHETIC DISCLOSURE NOTICE'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(
                FilledButton,
                'Request initial Contact association',
              ),
            )
            .onPressed,
        isNull,
      );
      await tester.enterText(find.byType(TextField).at(0), 'AC-ABC234');
      await tester.enterText(find.byType(TextField).at(1), 'CASE');
      await tester.ensureVisible(find.byType(CheckboxListTile));
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pump();
      await tester.ensureVisible(
        find.text('Request initial Contact association'),
      );
      await tester.tap(find.text('Request initial Contact association'));
      await tester.pumpAndSettle();
      expect(submissions, 1);
      expect(find.text('Create Contact'), findsNothing);
    },
  );
  testWidgets(
    'HQ review has no approval control and rejection uses the loaded revision',
    (tester) async {
      final dio = Dio();
      var rejected = false;
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (r, h) {
            expect(
              r.path,
              contains('/hq/tenants/demo/apps/app/contact-onboarding/request'),
            );
            if (r.method == 'POST') {
              expect(r.path, endsWith('/reject'));
              expect(r.data, {'revision': 4});
              rejected = true;
            }
            h.resolve(
              Response(
                requestOptions: r,
                statusCode: 200,
                data: {
                  'request_id': 'request',
                  'destination_app_id': 'app',
                  'revision': 4,
                  'status': rejected ? 'rejected' : 'pending',
                  'allowed_actions': rejected ? [] : ['reject'],
                  'account_number': 'AC-ABC234',
                  'requester_uid': 'member',
                  'evidence_reference': 'CASE',
                  'notice': 'NOTICE',
                  'sponsor_uids': [],
                },
              ),
            );
          },
        ),
      );
      final service = ContactOnboardingService(
        AfyaKitClient(dio),
        AfyaKitRoutes('hq'),
        'hq',
        isCurrent: () => true,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ContactOnboardingPanel(
              service: service,
              reviewTenant: 'demo',
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField).at(0), 'app');
      await tester.enterText(find.byType(TextField).at(1), 'request');
      await tester.tap(find.text('Load request'));
      await tester.pumpAndSettle();
      expect(find.text('Approve'), findsNothing);
      await tester.ensureVisible(find.text('Reject request'));
      await tester.tap(find.text('Reject request'));
      await tester.pumpAndSettle();
      expect(rejected, true);
      expect(find.textContaining('Status: rejected'), findsOneWidget);
    },
  );
  testWidgets(
    'disposed onboarding view cannot present a delayed request list',
    (tester) async {
      final dio = Dio();
      final pending = Completer<void>();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (r, h) async {
            await pending.future;
            h.resolve(
              Response(requestOptions: r, statusCode: 200, data: listing()),
            );
          },
        ),
      );
      final service = ContactOnboardingService(
        AfyaKitClient(dio),
        AfyaKitRoutes('demo'),
        'app',
        isCurrent: () => true,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ContactOnboardingPanel(service: service)),
        ),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      pending.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('SYNTHETIC DISCLOSURE NOTICE'), findsNothing);
    },
  );
}
