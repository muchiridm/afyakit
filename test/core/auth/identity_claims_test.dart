import 'dart:async';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:afyakit/core/api/afyakit/client.dart';
import 'package:afyakit/core/api/afyakit/routes/routes.dart';
import 'package:afyakit/core/auth/auth_session/services/auth_service.dart';
import 'package:afyakit/core/auth/auth_session/widgets/identity_claim_step.dart';

class FakeUser implements fb.User {
  @override
  String get uid => 'synthetic';
  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async =>
      'synthetic-token';
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeAuth implements fb.FirebaseAuth {
  @override
  fb.User? get currentUser => FakeUser();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('missing tenant account cannot trigger implicit registration', () async {
    final dio = Dio();
    final requests = <String>[];
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (r, h) {
          requests.add(r.method);
          h.reject(
            DioException(
              requestOptions: r,
              type: DioExceptionType.badResponse,
              response: Response(
                requestOptions: r,
                statusCode: 404,
                data: {'error': 'Tenant user not found'},
              ),
            ),
          );
        },
      ),
    );
    final service = AuthService(
      tenantId: 'demo',
      appId: 'app',
      client: AfyaKitClient(dio),
      routes: AfyaKitRoutes('demo'),
      firebaseAuth: FakeAuth(),
    );
    await expectLater(
      service.checkUserStatusAfterFirebaseLogin(),
      throwsA(isA<IdentityChoiceRequired>()),
    );
    expect(requests, ['GET']);
  });
  test(
    'backend onboarding distinguishes unbound people from HQ identity exceptions',
    () async {
      for (final next in ['link_contact', 'done']) {
        final dio = Dio();
        dio.interceptors.add(
          InterceptorsWrapper(
            onRequest: (request, handler) {
              expect(request.method, 'GET');
              handler.resolve(
                Response(
                  requestOptions: request,
                  statusCode: 200,
                  data: {
                    'uid': 'synthetic',
                    'tenantId': 'hq',
                    'status': 'active',
                    'onboarding': {
                      'required': next != 'done',
                      'next': next,
                      'missingFields': [],
                    },
                  },
                ),
              );
            },
          ),
        );
        final service = AuthService(
          tenantId: 'hq',
          appId: 'hq',
          client: AfyaKitClient(dio),
          routes: AfyaKitRoutes('hq'),
          firebaseAuth: FakeAuth(),
        );
        if (next == 'link_contact') {
          await expectLater(
            service.checkUserStatusAfterFirebaseLogin(),
            throwsA(isA<IdentityChoiceRequired>()),
          );
        } else {
          expect(
            (await service.checkUserStatusAfterFirebaseLogin()).next,
            OtpNextStep.done,
          );
        }
      }
    },
  );
  testWidgets(
    'claim submission requires deliberate acceptance and blocks new-person fallback',
    (tester) async {
      var status = 'none', revision = 0, registrations = 0;
      final actions = <String>[];
      Future<Map<String, dynamic>> request(
        String action, {
        int revision = 0,
        String? accountNumber,
      }) async {
        actions.add(action);
        if (action == 'submit') {
          expect(accountNumber, 'AC-ABC234');
          status = 'pending';
        }
        return {
          'status': status,
          'revision': action == 'submit' ? 1 : revision,
        };
      }

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: IdentityClaimStep(
                request: request,
                registerNew: () async {
                  registrations++;
                },
                reauthenticate: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(actions, ['get']);
      expect(registrations, 0);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Submit existing-record claim'),
            )
            .onPressed,
        isNull,
      );
      await tester.enterText(find.byType(TextField), 'AC-ABC234');
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Submit existing-record claim'));
      await tester.pumpAndSettle();
      expect(find.text('Claim status: pending'), findsOneWidget);
      expect(find.text('Register as a new person'), findsNothing);
      expect(registrations, 0);
      expect(actions, contains('submit'));
      expect(revision, 0);
    },
  );
  testWidgets('new-person registration needs separate confirmation', (
    tester,
  ) async {
    var registrations = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: IdentityClaimStep(
              request: (action, {revision = 0, accountNumber}) async => {
                'status': 'none',
                'revision': 0,
              },
              registerNew: () async {
                registrations++;
              },
              reauthenticate: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Register as a new person'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(registrations, 0);
    await tester.tap(find.text('Register new person'));
    await tester.pumpAndSettle();
    expect(registrations, 1);
  });
  testWidgets('disposed claim view rejects delayed status presentation', (
    tester,
  ) async {
    final pending = Completer<Map<String, dynamic>>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: IdentityClaimStep(
            request: (action, {revision = 0, accountNumber}) => pending.future,
            registerNew: () async {},
            reauthenticate: () {},
          ),
        ),
      ),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    pending.complete({'status': 'approved', 'revision': 2});
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('approved'), findsNothing);
  });
}
