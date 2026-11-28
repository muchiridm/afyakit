import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:afyakit/app/providers/app_profile_providers.dart';
import 'package:afyakit/core/api/afyakit/routes/routes.dart';
import 'package:afyakit/features/records/health_profiles/profiles_service.dart';
import 'package:afyakit/features/records/health_profiles/profile_models.dart';
import 'package:afyakit/features/records/health_profiles/widgets/representative_personal_screen.dart';
import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:afyakit/core/api/afyakit/client.dart';

void main() {
  testWidgets('destination enrolment requires current options and deliberate consent', (tester) async {
    final dio = Dio();
    final writes = <Map<String, dynamic>>[];
    dio.interceptors.add(InterceptorsWrapper(onRequest: (request, handler) {
      expect(request.path, contains('/representative-grants/synthetic-grant/enrolment/patient'));
      expect(request.headers['x-representative-grant-revision'], '3');
      if (request.method == 'POST') writes.add(Map<String, dynamic>.from(request.data as Map));
      handler.resolve(Response(requestOptions: request, statusCode: 200, data: request.method == 'POST'
        ? {'ok': true, 'profile_id': 'patient'}
        : {'destination_app_id': 'afyatracker', 'revision': 'original-revision',
          'allowed_actions': ['records.profile.enrol'],
          'consent': {'version': 'profile-app-sharing-v1', 'notice': 'Synthetic explicit consent notice'}}));
    }));
    final base = ProfilesService(api: AfyaKitClient(dio), routes: AfyaKitRoutes('demo'), isCurrent: () => true);
    await tester.pumpWidget(ProviderScope(overrides: [
      profilesServiceReadyProvider.overrideWith((ref) async => base),
      appIdProvider.overrideWithValue('afyatracker'),
    ], child: MaterialApp(home: RepresentativePersonalScreen(grant: RepresentativeProfileSummary(
      profileId: 'patient', fullName: 'Synthetic Patient',
      validUntil: DateTime.now().add(const Duration(hours: 1)), grantId: 'synthetic-grant', revision: 3,
      enrolmentActions: const ['records.profile.enrol'],
    )))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Review application enrolment'));
    await tester.pumpAndSettle();
    expect(writes, isEmpty);
    expect(find.textContaining('Synthetic explicit consent notice'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(writes, isEmpty);
    await tester.tap(find.text('Review application enrolment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('I authorize enrolment'));
    await tester.pumpAndSettle();
    expect(writes.single, {'destination_app_id': 'afyatracker', 'revision': 'original-revision',
      'accepted': true, 'notice_version': 'profile-app-sharing-v1'});
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'representative workspace exposes phone/email only and no clinical or enrolment actions',
    (tester) async {
      final dio = Dio();
      final writes = <Map<String, dynamic>>[];
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, handler) {
            expect(
              request.headers['x-representative-grant-id'],
              'synthetic-grant',
            );
            expect(request.headers['x-representative-grant-revision'], '3');
            if (request.method == 'PUT') {
              writes.add(Map<String, dynamic>.from(request.data as Map));
            }
            handler.resolve(
              Response(
                requestOptions: request,
                statusCode: 200,
                data: {
                  'profile': {
                    'profile_id': 'patient',
                    'full_name': 'Synthetic Patient',
                    'is_active': true,
                    'projection': 'representative',
                    'allowed_actions': [
                      'records.profile.read',
                      'records.profile.demographics.update',
                    ],
                  },
                },
              ),
            );
          },
        ),
      );
      final base = ProfilesService(
        api: AfyaKitClient(dio),
        routes: AfyaKitRoutes('demo'),
        isCurrent: () => true,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            profilesServiceReadyProvider.overrideWith((ref) async => base),
            appIdProvider.overrideWithValue('afyatracker'),
          ],
          child: MaterialApp(
            home: RepresentativePersonalScreen(
              grant: RepresentativeProfileSummary(
                profileId: 'patient',
                fullName: 'Synthetic Patient',
                validUntil: DateTime.now().add(const Duration(hours: 1)),
                grantId: 'synthetic-grant',
                revision: 3,
                allowedActions: const [
                  'records.profile.read',
                  'records.profile.demographics.update',
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Representing Synthetic Patient'), findsOneWidget);
      expect(
        find.textContaining('original timing cannot be established'),
        findsOneWidget,
      );
      expect(find.text('Clinical notes'), findsNothing);
      expect(find.text('Enrol existing'), findsNothing);
      await tester.tap(find.text('Edit profile phone/email'));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNWidgets(2));
      await tester.enterText(find.byType(TextField).at(0), '0700000000');
      await tester.enterText(
        find.byType(TextField).at(1),
        'synthetic@example.invalid',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(writes.single, {
        'phone': '0700000000',
        'email': 'synthetic@example.invalid',
      });
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  test(
    'grant headers stay local and late responses cannot cross a context change',
    () async {
      final dio = Dio();
      var valid = true;
      final started = Completer<void>(), release = Completer<void>();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, handler) async {
            expect(
              request.headers['x-representative-grant-id'],
              'synthetic-grant',
            );
            expect(request.headers['x-representative-grant-revision'], '3');
            expect(request.extra['sensitiveResponse'], true);
            started.complete();
            await release.future;
            handler.resolve(
              Response(
                requestOptions: request,
                statusCode: 200,
                data: {'confidential': 'SYNTHETIC'},
              ),
            );
          },
        ),
      );
      final scoped = AfyaKitClient(
        dio,
        contextHeaders: {
          'x-representative-grant-id': 'synthetic-grant',
          'x-representative-grant-revision': '3',
        },
        isContextCurrent: () => valid,
      );
      final pending = scoped.getUri<Object?>(
        Uri.parse('https://synthetic.invalid/profile'),
      );
      await started.future;
      valid = false;
      final denied = expectLater(pending, throwsStateError);
      release.complete();
      await denied;
      expect(
        dio.options.headers.containsKey('x-representative-grant-id'),
        false,
      );
    },
  );
  test('revoked scope invalidates the representative workspace', () async {
    final dio = Dio();
    var valid = true;
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) => handler.reject(
          DioException(
            requestOptions: request,
            response: Response(requestOptions: request, statusCode: 403),
            type: DioExceptionType.badResponse,
          ),
        ),
      ),
    );
    final api = AfyaKitClient(
      dio,
      isContextCurrent: () => valid,
      onContextDenied: () => valid = false,
    );
    await expectLater(
      api.getUri<Object?>(Uri.parse('https://synthetic.invalid/profile')),
      throwsA(isA<DioException>()),
    );
    expect(valid, false);
    expect(
      () => api.getUri<Object?>(Uri.parse('https://synthetic.invalid/profile')),
      throwsStateError,
    );
  });
}
