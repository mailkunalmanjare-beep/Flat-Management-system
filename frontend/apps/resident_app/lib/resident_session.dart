import 'package:core/core.dart';
import 'package:flutter/foundation.dart';

typedef Rec = Map<String, dynamic>;

/// Data API (reads under RLS). Writes go to Spring through [ApiClient].
SupabaseClient get db => Supabase.instance.client;

/// Online payment with the owner's Razorpay. Its checkout is a browser script, so the Android app uses UPI + screenshot (ADR-037).
bool razorpayOn(Map? orgSettings) => kIsWeb && orgSettings?['razorpay_key_id'] != null;

/// ADR-044: the main tenant must add or fix their part of the rent agreement.
bool agreementNeedsTenant(Map? a) => a != null && (a['status'] == 'WAITING_TENANT' || (a['status'] == 'REJECTED' && a['fixBy'] == 'TENANT'));

enum ResidentStatus { loading, signedOut, noInvite, notResident, error, ready }

/// Where the router may go, given the status (pure, unit-tested).
String? redirectFor(ResidentStatus status, String path) => switch (status) {
      ResidentStatus.loading => path == '/loading' ? null : '/loading',
      ResidentStatus.signedOut => path == '/login' ? null : '/login',
      ResidentStatus.noInvite || ResidentStatus.notResident || ResidentStatus.error => path == '/no-access' ? null : '/no-access',
      ResidentStatus.ready => const {'/login', '/no-access', '/loading'}.contains(path) ? '/' : null,
    };

/// Resident session on top of the shared [AppSession]: invite join (P2-RES-02), linked flats + switcher
/// (P2-RES-03), and the live unread-notification badge (P2-RNT-03).
class ResidentSession extends ChangeNotifier {
  ResidentSession(this.app) {
    app.addListener(_sync);
    _sync();
  }

  final AppSession app;
  ResidentStatus status = ResidentStatus.loading;
  String? error;
  List<Rec> flats = const [];
  String? flatId;
  int unread = 0;
  RealtimeChannel? _channel;
  bool _busy = false;
  bool _joinedThisSession = false;

  /// ADR-039: set when a signed-in resident lost every flat (moved out / removed) and was signed out; the login page says so.
  bool accessEnded = false;

  ApiClient get api => app.api;
  Me? get me => app.me;
  String get userId => app.auth.currentUser!.id;

  /// Who the resident signed in as (shown on the "no invite" page).
  /// ADR-033: residents' Supabase emails are internal, so show the mobile number.
  String get signedInAs => app.me?.phone ?? app.auth.currentUser?.phone ?? '';

  Rec? get flat => flats.where((f) => f['flat_id'] == flatId).firstOrNull;
  bool get isPrimary => flat?['relation'] == 'PRIMARY';
  String? get occupantId => flat?['occupant_id'] as String?;

  void selectFlat(String id) {
    flatId = id;
    notifyListeners();
    refreshCounts();
  }

  /// Sidebar badges (RWSidebar): unpaid bills, open complaints, unread notices for the selected flat.
  ({int bills, int complaints, int notices}) counts = (bills: 0, complaints: 0, notices: 0);

  /// Badge on Rent agreement (residents cannot read that table, so it comes from Spring).
  bool agreementDue = false;

  Future<void> _refreshAgreement(String flat) async {
    bool due = false;
    try {
      if (isPrimary) due = agreementNeedsTenant((await api.get('/resident/rent-agreement', query: {'flatId': flat}))['agreement'] as Map?);
    } on ApiFailure {
      return; // keep the last known badge
    }
    if (flat != flatId) return; // switched flats meanwhile
    agreementDue = due;
    notifyListeners();
  }

  Future<void> refreshCounts() async {
    final occupant = occupantId, flat = flatId;
    if (occupant == null || flat == null) return;
    _refreshAgreement(flat);
    try {
      final r = await Future.wait<List<dynamic>>([
        db.from('invoices').select('id').eq('occupant_id', occupant).inFilter('status', const ['UNPAID', 'PARTIAL', 'OVERDUE']),
        db.from('complaints').select('id').eq('flat_id', flat).inFilter('status', const ['OPEN', 'IN_PROGRESS', 'REOPENED']),
        db.from('notices').select('id, notice_reads(user_id)').limit(200),
      ]);
      counts = (
        bills: r[0].length,
        complaints: r[1].length,
        notices: r[2].where((n) => (n['notice_reads'] as List).isEmpty).length,
      );
      notifyListeners();
    } catch (_) {}
  }

  Future<Map<String, dynamic>?>? _owner;

  /// The landlord: name, phone, organization (GET /resident/owner). Loaded once per sign-in.
  Future<Map<String, dynamic>?> owner() => _owner ??= api
      .get('/resident/owner')
      .then((v) => (v as Map).cast<String, dynamic>())
      .then<Map<String, dynamic>?>((v) => v, onError: (Object _) => null);

  Future<void> _sync() async {
    if (_busy) return;
    _busy = true;
    try {
      switch (app.status) {
        case SessionStatus.loading:
          status = ResidentStatus.loading;
        case SessionStatus.signedOut:
          status = ResidentStatus.signedOut;
          flats = const [];
          flatId = null;
          _joinedThisSession = false;
          _owner = null;
          await _unsubscribe();
        case SessionStatus.needsMfa:
          status = ResidentStatus.notResident;
        case SessionStatus.needsOnboarding:
          // First sign-in: match the invite; then a fresh token carries org_id + app_role.
          if (await _join()) {
            _busy = false;
            await app.refreshAfterOnboarding();
            return;
          }
        case SessionStatus.ready:
          if (app.me?.role != 'RESIDENT') {
            status = ResidentStatus.notResident;
          } else {
            if (!_joinedThisSession) await _join(quiet: true); // picks up invites for more flats (P2-RES-03)
            await _loadFlats();
          }
      }
    } finally {
      _busy = false;
    }
    notifyListeners();
  }

  /// True when linked to at least one flat.
  Future<bool> _join({bool quiet = false}) async {
    try {
      await api.post('/resident/join', const {});
      _joinedThisSession = true;
      return true;
    } on ApiFailure catch (e) {
      _joinedThisSession = true;
      if (quiet) return false;
      status = e.code == 'NO_INVITE' ? ResidentStatus.noInvite : ResidentStatus.error;
      error = e.message;
      return false;
    }
  }

  Future<void> _loadFlats() async {
    try {
      final rows = await db
          .from('user_flats')
          .select('flat_id, relation, occupant_id, flats(number, properties(name), blocks(name))')
          .eq('user_id', userId)
          .order('created_at');
      flats = rows.cast<Rec>();
      if (flats.isEmpty) {
        // ADR-039: moved out or removed (P2-RES-06): sign out everywhere here; the login page explains why.
        // After _sync returns (it ignores calls while busy), so the signed-out state is handled the normal way.
        accessEnded = true;
        status = ResidentStatus.loading;
        Future.microtask(app.signOut);
        return;
      }
      accessEnded = false;
      if (flat == null) flatId = flats.first['flat_id'] as String;
      status = ResidentStatus.ready;
      await refreshUnread();
      refreshCounts();
      _subscribe();
    } catch (e) {
      status = ResidentStatus.error;
      error = e is PostgrestException ? e.message : '$e';
    }
  }

  /// Bumped when a BILL or PAYMENT notification arrives (Realtime); the dashboard and Bills reload.
  final moneyTick = ValueNotifier<int>(0);

  Future<void> refreshUnread() async {
    final r = await db.from('notifications').select('id').isFilter('read_at', null).count(CountOption.exact);
    unread = r.count;
    notifyListeners();
  }

  /// New notifications arrive live (Realtime, RLS: own rows only).
  void _subscribe() {
    if (_channel != null) return;
    _channel = db
        .channel('notifications-$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'user_id', value: userId),
          callback: (change) {
            unread++;
            // a new bill, charge or payment: money screens reload on their own
            if (const ['BILL', 'PAYMENT'].contains(change.newRecord['type'])) moneyTick.value++;
            refreshCounts();
            notifyListeners();
          },
        )
        .subscribe();
  }

  Future<void> _unsubscribe() async {
    if (_channel != null) await db.removeChannel(_channel!);
    _channel = null;
  }

  /// Retry from the "no invite" page (after the owner sends one).
  Future<void> retry() async {
    status = ResidentStatus.loading;
    notifyListeners();
    _joinedThisSession = false;
    await app.reload();
  }

  Future<void> signOut() => app.signOut();

  String flatLabel(Rec? f) {
    final x = f?['flats'] as Rec?;
    if (x == null) return '—';
    final block = (x['blocks'] as Rec?)?['name'];
    return '${block == null ? '' : '$block-'}${x['number']} · ${(x['properties'] as Rec?)?['name'] ?? ''}';
  }

  bool _disposed = false;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners(); // a read can finish after sign-out
  }

  @override
  void dispose() {
    _disposed = true;
    app.removeListener(_sync);
    _unsubscribe();
    super.dispose();
  }
}
