// lib/core/api/afyakit/routes/routes_hq.dart

part of 'routes.dart';

extension AfyaKitHqRoutes on AfyaKitRoutes {
  // ═════════════════════════════════════════════
  // Tenants
  // /api/hq/tenants
  // ═════════════════════════════════════════════

  Uri representativeTransition(String tenant, String account) => _uriCore(
    'hq/tenants/${_seg(tenant)}/representative-transitions/${_seg(account)}',
  );

  Uri hqContactOnboarding(
    String tenant,
    String app,
    String id, {
    String? action,
  }) => _uriCore(
    'hq/tenants/${_seg(tenant)}/apps/${_seg(app)}/contact-onboarding/${_seg(id)}${action == null ? '' : '/${_seg(action)}'}',
  );

  Uri listTenants() => _hqTenants();

  Uri createTenant() => _hqTenants();

  Uri getTenant(String tenantId) => _hqTenant(tenantId);

  Uri updateTenant(String tenantId) => _hqTenant(tenantId);

  /// DELETE /api/hq/tenants/:tenantId; use hard=true for ?hard=1.
  Uri deleteTenant(String tenantId, {bool hard = false}) => _uriCore(
    'hq/tenants/${_seg(tenantId)}',
    query: hard ? {'hard': '1'} : null,
  );

  Uri setTenantStatus(String tenantId) =>
      _uriCore('hq/tenants/${_seg(tenantId)}/status');

  /// No corresponding route exists in the supplied HQ backend.
  /// Retained only to make old callers fail explicitly instead of receiving 404.
  Uri setTenantFlag(String tenantId, String key) => throw UnsupportedError(
    'HQ tenant flags endpoint is not registered in the backend.',
  );

  Uri setTenantOwner(String tenantId) =>
      _uriCore('hq/tenants/${_seg(tenantId)}/owner');

  /// DELETE requires exactly one of uid or email; mode is demote or remove.
  Uri removeTenantOwner(
    String tenantId, {
    String? uid,
    String? email,
    String? mode,
  }) {
    if ((uid == null || uid.trim().isEmpty) ==
        (email == null || email.trim().isEmpty)) {
      throw ArgumentError('Specify exactly one of uid or email.');
    }
    if (mode != null && mode != 'demote' && mode != 'remove') {
      throw ArgumentError.value(mode, 'mode', 'Expected demote or remove');
    }
    return _uriCore(
      'hq/tenants/${_seg(tenantId)}/owner',
      query: {
        if (uid != null && uid.trim().isNotEmpty) 'uid': uid.trim(),
        if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
        if (mode != null) 'mode': mode,
      },
    );
  }

  // ═════════════════════════════════════════════
  // Tenant contacts (HQ-owned shared contact lifecycle)
  // /api/hq/tenants/:tenantId/contacts
  // ═════════════════════════════════════════════

  /// Tenant-wide contacts directory, not scoped to any individual application.
  /// GET /api/hq/tenants/:tenantId/contacts?limit=50&cursor=AC-XXXXXX
  Uri listHqTenantContacts(String tenantId, {int limit = 50, String? cursor}) =>
      _uriCore(
        'hq/tenants/${_seg(tenantId)}/contacts',
        query: <String, String>{
          'limit': '$limit',
          if (cursor != null && cursor.trim().isNotEmpty)
            'cursor': cursor.trim().toUpperCase(),
        },
      );

  /// POST /api/hq/tenants/:tenantId/contacts
  /// Body includes app_id and either person or organization data.
  Uri createHqTenantContact(String tenantId) =>
      _uriCore('hq/tenants/${_seg(tenantId)}/contacts');

  /// PATCH /api/hq/tenants/:tenantId/contacts/:accountNumber
  Uri updateHqTenantContact(String tenantId, String accountNumber) =>
      _hqTenantContact(tenantId, accountNumber);

  /// GET /api/hq/tenants/:tenantId/contacts/:accountNumber
  Uri getHqTenantContact(String tenantId, String accountNumber) =>
      _hqTenantContact(tenantId, accountNumber);

  /// GET /api/hq/tenants/:tenantId/contacts/:accountNumber/dependencies
  /// Preview only; not a retention clearance or permission to delete.
  Uri getHqTenantContactDependencies(String tenantId, String accountNumber) =>
      _uriCore('${_hqTenantContactPath(tenantId, accountNumber)}/dependencies');

  /// POST /api/hq/tenants/:tenantId/contacts/:accountNumber/archive
  /// Body: confirm_account_number, reason (15–1000 characters).
  Uri archiveHqTenantContact(String tenantId, String accountNumber) =>
      _uriCore('${_hqTenantContactPath(tenantId, accountNumber)}/archive');

  /// POST /api/hq/tenants/:tenantId/contacts/:accountNumber/restore
  /// Body: confirm_account_number, reason (15–1000 characters).
  Uri restoreHqTenantContact(String tenantId, String accountNumber) =>
      _uriCore('${_hqTenantContactPath(tenantId, accountNumber)}/restore');

  /// DELETE /api/hq/tenants/:tenantId/contacts/:accountNumber
  /// Body: confirm_account_number, reason.
  Uri permanentlyDeleteHqTenantContact(String tenantId, String accountNumber) =>
      _hqTenantContact(tenantId, accountNumber);

  // ═════════════════════════════════════════════
  // Tenant apps
  // /api/hq/tenants/:tenantId/apps
  // ═════════════════════════════════════════════

  Uri listTenantApps(String tenantId) => _hqTenantApps(tenantId);

  Uri createTenantApp(String tenantId) => _hqTenantApps(tenantId);

  Uri getTenantApp(String tenantId, String appId) => _hqApp(tenantId, appId);

  Uri updateTenantApp(String tenantId, String appId) => _hqApp(tenantId, appId);

  Uri deleteTenantApp(String tenantId, String appId) => _hqApp(tenantId, appId);

  // ═════════════════════════════════════════════
  // App domains
  // /api/hq/tenants/:tenantId/apps/:appId/domains
  // ═════════════════════════════════════════════

  Uri listAppDomains(String tenantId, String appId) =>
      _hqAppDomains(tenantId, appId);

  Uri addAppDomain(String tenantId, String appId) =>
      _hqAppDomains(tenantId, appId);

  /// POST domain transfer. Body requires expectedSourceTenantId,
  /// expectedSourceAppId, confirmDomain, and reason.
  Uri transferAppDomain(String tenantId, String appId, String domain) =>
      _uriCore(
        'hq/tenants/${_seg(tenantId)}'
        '/apps/${_seg(appId)}'
        '/domains/${_seg(domain)}/transfer',
      );

  Uri verifyAppDomain(String tenantId, String appId, String domain) => _uriCore(
    'hq/tenants/${_seg(tenantId)}'
    '/apps/${_seg(appId)}'
    '/domains/${_seg(domain)}/verify',
  );

  Uri makePrimaryAppDomain(String tenantId, String appId, String domain) =>
      _uriCore(
        'hq/tenants/${_seg(tenantId)}'
        '/apps/${_seg(appId)}'
        '/domains/${_seg(domain)}/primary',
      );

  Uri updateAppDomain(String tenantId, String appId, String domain) =>
      _hqAppDomain(tenantId, appId, domain);

  Uri removeAppDomain(String tenantId, String appId, String domain) =>
      _hqAppDomain(tenantId, appId, domain);

  // ═════════════════════════════════════════════
  // App Zoho Books
  // /api/hq/tenants/:tenantId/apps/:appId/zoho
  // ═════════════════════════════════════════════

  /// One resource URI is shared by GET, PUT, PATCH and DELETE.
  Uri getTenantAppZoho(String tenantId, String appId) =>
      _hqAppZoho(tenantId, appId);

  // Compatibility aliases use the same app-owned resource.
  Uri getAppZoho(String tenantId, String appId) =>
      getTenantAppZoho(tenantId, appId);

  Uri putAppZoho(String tenantId, String appId) =>
      getTenantAppZoho(tenantId, appId);

  Uri updateAppZoho(String tenantId, String appId) =>
      getTenantAppZoho(tenantId, appId);

  Uri deleteAppZoho(String tenantId, String appId) =>
      getTenantAppZoho(tenantId, appId);

  // ═════════════════════════════════════════════
  // Global users
  // /api/hq/users
  // ═════════════════════════════════════════════

  Uri listGlobalUsers({
    String? tenant,
    String? search,
    int limit = 50,
  }) => _uriCore(
    'hq/users',
    query: <String, String>{
      if (tenant != null && tenant.trim().isNotEmpty) 'tenantId': tenant.trim(),
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      'limit': '$limit',
    },
  );

  Uri fetchUserMemberships(String uid) =>
      _uriCore('hq/users/${_seg(uid)}/memberships');

  /// POST /api/hq/users/:uid/email-change/start
  Uri startTenantEmailChange(String uid) =>
      _uriCore('hq/users/${_seg(uid)}/email-change/start');

  /// POST /api/hq/users/:uid/email-change/verify
  Uri verifyTenantEmailChange(String uid) =>
      _uriCore('hq/users/${_seg(uid)}/email-change/verify');

  Uri deleteGlobalUser(String uid) => _uriCore('hq/users/${_seg(uid)}');

  // ═════════════════════════════════════════════
  // Superadmins
  // /api/hq/superadmins
  // ═════════════════════════════════════════════

  Uri listSuperAdmins() => _uriCore('hq/superadmins');

  Uri setSuperAdmin(String uid) => _uriCore('hq/superadmins/${_seg(uid)}');

  // ─────────────────────────────────────────────
  // Private helpers
  // ─────────────────────────────────────────────

  Uri _hqTenants() => _uriCore('hq/tenants');

  Uri _hqTenant(String tenantId) => _uriCore('hq/tenants/${_seg(tenantId)}');

  String _hqTenantContactPath(String tenantId, String accountNumber) =>
      'hq/tenants/${_seg(tenantId)}/contacts/${_seg(accountNumber)}';

  Uri _hqTenantContact(String tenantId, String accountNumber) =>
      _uriCore(_hqTenantContactPath(tenantId, accountNumber));

  Uri _hqTenantApps(String tenantId) =>
      _uriCore('hq/tenants/${_seg(tenantId)}/apps');

  Uri _hqApp(String tenantId, String appId) => _uriCore(
    'hq/tenants/${_seg(tenantId)}'
    '/apps/${_seg(appId)}',
  );

  Uri _hqAppDomains(String tenantId, String appId) => _uriCore(
    'hq/tenants/${_seg(tenantId)}'
    '/apps/${_seg(appId)}'
    '/domains',
  );

  Uri _hqAppDomain(String tenantId, String appId, String domain) => _uriCore(
    'hq/tenants/${_seg(tenantId)}'
    '/apps/${_seg(appId)}'
    '/domains/${_seg(domain)}',
  );

  Uri _hqAppZoho(String tenantId, String appId) => _uriCore(
    'hq/tenants/${_seg(tenantId)}'
    '/apps/${_seg(appId)}'
    '/zoho',
  );
}
