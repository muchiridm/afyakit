import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:afyakit/app/providers/app_profile_providers.dart';
import 'package:afyakit/core/api/afyakit/client.dart';
import 'package:afyakit/core/api/afyakit/routes/routes.dart';
import 'package:afyakit/features/records/health_profiles/profiles_service.dart';
import 'package:afyakit/features/records/health_profiles/widgets/personal_archive_screen.dart';

void main() {
  testWidgets('archive offers backend-authorized reads without enrolment or mutations', (tester) async {
    final dio = Dio();
    dio.interceptors.add(InterceptorsWrapper(onRequest: (req, handler) {
      if (req.method == 'POST') {
        expect(req.path, endsWith('/personal-archive/patient/documents/doc/download'));
        expect(req.responseType, ResponseType.bytes);
        handler.reject(DioException(requestOptions: req, type: DioExceptionType.badResponse,
          response: Response(requestOptions: req, statusCode: 403)));
        return;
      }
      expect(req.method, 'GET');
      expect(req.path, endsWith('/personal-archive/patient'));
      handler.resolve(Response(requestOptions: req, statusCode: 200, data: {
        'allowed_actions': ['read'],
        'metrics': [{'type': 'weight', 'primary_value': 65, 'recorded_at': '2026-01-01', 'allowed_actions': ['read']}],
        'documents': [{'document_id': 'doc', 'file_name': 'patient-document.pdf', 'allowed_actions': ['read']}],
        'prescriptions': [{'prescription_id': 'rx', 'file_name': 'personal.pdf', 'allowed_actions': ['read']},
          {'prescription_id': 'hidden', 'file_name': 'hidden.pdf', 'allowed_actions': []}],
      }));
    }));
    final service = ProfilesService(api: AfyaKitClient(dio), routes: AfyaKitRoutes('demo'), isCurrent: () => true);
    await tester.pumpWidget(ProviderScope(overrides: [
      profilesServiceReadyProvider.overrideWith((ref) async => service),
      appIdProvider.overrideWithValue('afyatracker'),
    ], child: const MaterialApp(home: PersonalArchiveScreen(profileId: 'patient'))));
    await tester.pumpAndSettle();
    expect(find.text('weight: 65'), findsOneWidget);
    expect(find.text('personal.pdf'), findsOneWidget);
    expect(find.text('patient-document.pdf'), findsOneWidget);
    expect(find.text('hidden.pdf'), findsNothing);
    expect(find.textContaining('Read-only records'), findsOneWidget);
    expect(find.text('Upload'), findsNothing);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Enrol'), findsNothing);
    await tester.tap(find.text('patient-document.pdf'));
    await tester.pumpAndSettle();
    expect(find.text('Personal archive unavailable.'), findsOneWidget);
    expect(find.text('patient-document.pdf'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
