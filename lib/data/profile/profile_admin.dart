part of '../database_service.dart';

bool _profileBool(dynamic value, [bool fallback = false]) {
  if (value == true) return true;
  if (value == false) return false;
  if (value == 1) return true;
  if (value == 0) return false;
  if (value is String) {
    final s = value.trim().toLowerCase();
    if (s == 'true' || s == '1' || s == 'yes') return true;
    if (s == 'false' || s == '0' || s == 'no') return false;
  }
  return fallback;
}

// A display-settings cache (or the persisted login record) is not evidence
// of the current server-side developer role. Scope authority to the live
// authenticated account and invalidate it on every account transition.
String? _verifiedProfileAdminOwner;
int _profileAuthorityGeneration = 0;
StreamSubscription<dynamic>? _profileAuthoritySubscription;
String? _observedProfileOwner;
Future<void>? _profileServerRefresh;
int? _profileServerRefreshGeneration;
String? _profileServerRefreshOwner;

void _invalidateProfileAuthority() {
  _profileAuthorityGeneration++;
  _verifiedProfileAdminOwner = null;
  if (_settings.isAdmin) {
    _settings = _settings.copyWith(isAdmin: false);
    _settingsController.add(_settings);
  }
}

extension ProfileAdminAuthority on DatabaseService {
  String? get _authenticatedProfileOwner {
    final auth = _pocketBase?.authStore;
    final id = auth?.record?.id.trim();
    return auth?.isValid == true && id != null && id.isNotEmpty ? id : null;
  }

  bool get canViewVerifiedProfileAdmin {
    final owner = _authenticatedProfileOwner;
    return owner != null && owner == _verifiedProfileAdminOwner &&
        owner == _settings.userId && _settings.isAdmin;
  }

  void _observeProfileAuthority() {
    if (_profileAuthoritySubscription != null) return;
    final auth = _pb.authStore;
    _observedProfileOwner = _authenticatedProfileOwner;
    _profileAuthoritySubscription = auth.onChange.listen((event) {
      final owner = event.token.isEmpty ? null : event.record?.id.trim();
      if (_observedProfileOwner == owner) return;
      _observedProfileOwner = owner;
      _invalidateProfileAuthority();
    });
  }

  Future<void> _refreshProfileFromServerOnce() async {
    await ensurePocketBaseReady(verifyReachability: false);
    _observeProfileAuthority();
    final owner = _authenticatedProfileOwner;
    final generation = _profileAuthorityGeneration;
    if (owner == null) throw _ProfileFetchFailedException(401, 'Not signed in');
    final active = _profileServerRefresh;
    if (active != null && _profileServerRefreshGeneration == generation &&
        _profileServerRefreshOwner == owner) {
      return active;
    }
    late final Future<void> run;
    run = (() async {
      final data = await getCurrentUserProfileMap().timeout(
        const Duration(seconds: 8),
      );
      if (_authenticatedProfileOwner != owner ||
          _profileAuthorityGeneration != generation ||
          data['id']?.toString() != owner) {
        throw _ProfileFetchFailedException(409, 'Profile session changed');
      }
      _applyProfileFromPbMap(data, verifiedOwner: owner);
      await _mirrorProfileSettingsToDeviceCache();
    })().whenComplete(() {
      if (identical(_profileServerRefresh, run)) {
        _profileServerRefresh = null;
        _profileServerRefreshGeneration = null;
        _profileServerRefreshOwner = null;
      }
    });
    _profileServerRefresh = run;
    _profileServerRefreshGeneration = generation;
    _profileServerRefreshOwner = owner;
    return run;
  }

  // Opening About must restore the verified admin menu even after a failed
  // cached boot. One bounded retry; no health probe or bulk-history dependency.
  Future<void> refreshProfileForDiagnostics() async {
    final owner = _authenticatedProfileOwner;
    final generation = _profileAuthorityGeneration;
    if (owner == null) return;
    for (var attempt = 0; attempt < 2; attempt++) {
      if (_authenticatedProfileOwner != owner ||
          _profileAuthorityGeneration != generation) return;
      try {
        await _refreshProfileFromServerOnce();
        return;
      } catch (_) {
        if (attempt == 0) {
          await Future<void>.delayed(const Duration(milliseconds: 600));
        }
      }
    }
  }
}
