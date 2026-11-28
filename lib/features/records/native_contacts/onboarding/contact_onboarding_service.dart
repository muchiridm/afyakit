import 'package:afyakit/app/providers/app_profile_providers.dart';
import 'package:afyakit/core/api/afyakit/client.dart';
import 'package:afyakit/core/api/afyakit/providers.dart';
import 'package:afyakit/core/api/afyakit/routes/routes.dart';
import 'package:afyakit/core/auth/auth_user/providers/current_users_providers.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final contactOnboardingServiceProvider =
    FutureProvider.autoDispose<ContactOnboardingService>((ref) async {
      final app = ref.watch(appIdProvider);
      ref.watch(currentUserValueProvider);
      final routes = ref.watch(afyakitRoutesProvider);
      final uid = FirebaseAuth.instance.currentUser?.uid;
      var disposed = false;
      ref.onDispose(() => disposed = true);
      final client = await ref.watch(afyakitClientFutureProvider.future);
      return ContactOnboardingService(
        client,
        routes,
        app,
        isCurrent: () =>
            !disposed &&
            uid != null &&
            FirebaseAuth.instance.currentUser?.uid == uid,
      );
    });

class ContactOnboardingService {
  const ContactOnboardingService(
    this.api,
    this.routes,
    this.appId, {
    required this.isCurrent,
  });
  final AfyaKitClient api;
  final AfyaKitRoutes routes;
  final String appId;
  final bool Function() isCurrent;
  void _check() {
    if (!isCurrent()) throw StateError('Onboarding context changed');
  }

  Future<Map<String, dynamic>> _request(
    Uri uri, [
    Map<String, Object?>? data,
  ]) async {
    _check();
    try {
      final response = data == null
          ? await api.getUri<Object?>(uri)
          : await api.postUri<Object?>(uri, data: data);
      _check();
      if (response.data is! Map) {
        throw const FormatException('Invalid onboarding response');
      }
      return Map<String, dynamic>.from(response.data as Map);
    } catch (_) {
      throw StateError(
        'Contact onboarding unavailable. Refresh in the current account and application.',
      );
    }
  }

  Future<Map<String, dynamic>> governance() =>
      _request(routes.representativeManagement());
  Future<Map<String, dynamic>> revokeManagedGrant(Map<String, dynamic> row) =>
      _request(
        routes.relinquishGrant(
          row['app_id'] as String,
          row['grant_id'] as String,
        ),
        {
          'revision': row['revision'],
          'reason': 'Explicit personal revocation or relinquishment',
        },
      );
  Future<Map<String, dynamic>> transition(String tenant, String account) =>
      _request(routes.representativeTransition(tenant, account));
  Future<Map<String, dynamic>> continueRestriction(
    String tenant,
    String account,
    Map<String, dynamic> decision,
    String evidence,
  ) => _request(routes.representativeTransition(tenant, account), {
    'revision': decision['revision'],
    'context_revision': decision['context_revision'],
    'disposition': 'continued_restriction',
    'reason': 'independent_authority_review',
    'evidence_reference': evidence,
    'independent': true,
    'authority_verified': true,
  });
  Future<Map<String, dynamic>> list() =>
      _request(routes.contactOnboardingRequests());
  Future<Map<String, dynamic>> submit({
    required String account,
    required String evidence,
    required String notice,
    int revision = 0,
    List<String> sponsors = const [],
  }) => _request(routes.contactOnboardingRequests(), {
    'account_number': account.trim(),
    'destination_app_id': appId,
    'evidence_reference': evidence.trim(),
    'revision': revision,
    'accepted': true,
    'notice_version': notice,
    'sponsor_uids': sponsors,
  });
  Future<Map<String, dynamic>> cancel(String id, int revision) =>
      _request(routes.cancelContactOnboarding(id), {'revision': revision});
  Future<Map<String, dynamic>> review(String tenant, String app, String id) =>
      _request(routes.hqContactOnboarding(tenant, app, id));
  Future<Map<String, dynamic>> reject(
    String tenant,
    String app,
    String id,
    int revision,
  ) => _request(routes.hqContactOnboarding(tenant, app, id, action: 'reject'), {
    'revision': revision,
  });
}
