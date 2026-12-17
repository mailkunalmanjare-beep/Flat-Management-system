import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'sample_owner.dart';

/// MOB-03: a made-up tenant (or, with [sampleOwner], their owner) served from this device, so the real screens can be opened without an account.
/// Used by the layout tests and by `demo_main.dart` (emulators). Nothing here reaches the live project.
Future<AppSession> sampleSession() async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((r) async {
    if (WebSocketTransformer.isUpgradeRequest(r)) {
      // Realtime: says yes to everything and never sends news
      final socket = await WebSocketTransformer.upgrade(r);
      socket.listen((m) {
        final q = jsonDecode(m as String);
        final answer = {'status': 'ok', 'response': const {}};
        socket.add(jsonEncode(q is List
            ? [q[0], q[1], q[2], 'phx_reply', answer]
            : {'topic': q['topic'], 'event': 'phx_reply', 'ref': q['ref'], 'join_ref': q['join_ref'], 'payload': answer}));
      });
      return;
    }
    await r.drain<void>();
    final (int status, Object? body) = _answer(r.uri, r.headers.value('accept') ?? '');
    r.response
      ..statusCode = status
      ..persistentConnection = false
      ..headers.contentType = ContentType.json
      ..headers.set('content-range', '0-0/3')
      ..write(jsonEncode(body));
    await r.response.close();
  });
  final base = 'http://127.0.0.1:${server.port}';
  await Supabase.initialize(
    url: base,
    publishableKey: 'sample',
    debug: false,
    authOptions: FlutterAuthClientOptions(
      localStorage: const EmptyLocalStorage(),
      pkceAsyncStorage: _NoStorage(),
      detectSessionInUri: false,
      autoRefreshToken: false,
    ),
  );
  await Supabase.instance.client.auth.recoverSession(jsonEncode(_session()));
  return AppSession(api: ApiClient(dio: Dio(BaseOptions(baseUrl: '$base/api'))));
}

Map<String, dynamic> _session() {
  String part(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  final exp = DateTime.now().add(const Duration(days: 1)).millisecondsSinceEpoch ~/ 1000;
  return {
    'access_token': '${part({'alg': 'HS256', 'typ': 'JWT'})}.${part({'sub': _user, 'exp': exp, 'aal': 'aal2'})}.c2ln',
    'refresh_token': 'sample',
    'token_type': 'bearer',
    'expires_in': 86400,
    'expires_at': exp,
    'user': {
      'id': _user,
      'aud': 'authenticated',
      'app_metadata': const {},
      'user_metadata': const {},
      'created_at': _ago(300),
      'factors': [
        {'id': 'f1', 'friendly_name': 'Authenticator 1765432100000', 'factor_type': 'totp', 'status': 'verified', 'created_at': _ago(9), 'updated_at': _ago(9)},
      ],
    },
  };
}

class _NoStorage extends GotrueAsyncStorage {
  @override
  Future<String?> getItem({required String key}) async => null;
  @override
  Future<void> removeItem({required String key}) async {}
  @override
  Future<void> setItem({required String key, required String value}) async {}
}

const _user = '00000000-0000-4000-8000-000000000001';
const _flat = '00000000-0000-4000-8000-000000000305';

/// Set by tests: police application / agreement in another state, and "no internet".
String policeStatus = 'REJECTED';
bool failEverything = false;

/// True: the owner of the building is signed in instead of a tenant. Set it before [sampleSession].
bool sampleOwner = false;

String _ago(int days) => DateTime.now().toUtc().subtract(Duration(days: days)).toIso8601String();
String _day(int days) => DateTime.now().add(Duration(days: days)).toIso8601String().substring(0, 10);
String _month(int back) {
  final n = DateTime.now(), m = DateTime(n.year, n.month - back);
  return '${m.year}-${m.month.toString().padLeft(2, '0')}';
}

final _items = [
  {'charge_type': 'RENT', 'description': 'Rent', 'qty': 1, 'rate': 125000, 'amount': 125000},
  {'charge_type': 'MAINTENANCE', 'description': 'Society maintenance and common area electricity', 'qty': 1, 'rate': 3500, 'amount': 3500},
  {'charge_type': 'WATER', 'description': 'Water', 'qty': 12, 'rate': 45.5, 'amount': 546},
];

Map<String, dynamic> _bill(int back, String status, num paid) => {
      'id': 'bill$back',
      'invoice_no': 'INV/2026/00${40 - back}',
      'kind': 'MONTHLY',
      'period': _month(back),
      'total': 129046,
      'discount': 0,
      'amount_paid': paid,
      'due_date': '${_month(back)}-05',
      'grace_days': 5,
      'status': status,
      'invoice_items': _items,
      'payments': [for (final p in _payments) if (p['invoice_id'] == 'bill$back') p],
    };

final List<Map<String, dynamic>> _payments = [
  for (var k = 2; k < 7; k++)
    {
      'id': 'pay$k',
      'invoice_id': 'bill$k',
      'type': 'INVOICE',
      'amount': 129046,
      'mode': k.isEven ? 'UPI' : 'BANK_TRANSFER',
      'source': 'MANUAL',
      'reference': '4123456789$k${k}1',
      'gateway_payment_id': null,
      'paid_at': '${_month(k)}-04T10:15:00Z',
      'receipt_no': 'RCT/2026/00${30 - k}',
      'reverses_payment_id': null,
      'invoices': {'invoice_no': 'INV/2026/00${40 - k}', 'period': _month(k), 'kind': 'MONTHLY', 'total': 129046, 'invoice_items': _items, 'payments': const []},
      'occupants': {'name': 'Priyanka Raghunathan Deshmukh'},
      'flats': {'number': '305', 'blocks': {'name': 'B Wing'}, 'properties': {'name': 'Shree Ganesh Residency'}},
    },
];

final _bills = [_bill(0, 'PARTIAL', 29046), _bill(1, 'OVERDUE', 0), for (var k = 2; k < 7; k++) _bill(k, 'PAID', 129046)];

final _tables = <String, List<Map<String, dynamic>>>{
  'user_flats': [
    {'flat_id': _flat, 'relation': 'PRIMARY', 'occupant_id': 'occ1', 'flats': {'number': '305', 'properties': {'name': 'Shree Ganesh Residency'}, 'blocks': {'name': 'B Wing'}}},
    {'flat_id': 'flat2', 'relation': 'FAMILY', 'occupant_id': 'occ2', 'flats': {'number': '1204', 'properties': {'name': 'Lake View Towers Phase 2'}, 'blocks': null}},
  ],
  'invoices': _bills,
  'payments': _payments,
  'leases': [
    {
      'id': 'lease1',
      'monthly_rent': 125000,
      'deposit_amount': 375000,
      'due_day': 5,
      'grace_days': 5,
      'rent_increase_pct': 7.5,
      'start_date': _day(-200),
      'end_date': _day(165),
      'deposits': [
        {'id': 'dep1', 'amount': 375000, 'received': 250000, 'refunded': 0, 'status': 'PARTIAL'},
      ],
    },
  ],
  'lease_requests': [
    {'type': 'RENEW', 'requested_date': _day(500), 'status': 'PENDING', 'decision_note': null},
  ],
  'notices': [
    {'id': 'n1', 'title': 'Water supply will be closed on Sunday for tank cleaning', 'body': 'The overhead tanks of all wings are cleaned on Sunday from 10 am to 4 pm. Please store enough water.', 'published_at': _ago(0), 'notice_reads': const []},
    {'id': 'n2', 'title': 'Society meeting', 'body': 'Annual general meeting in the club house.', 'published_at': _ago(9), 'notice_reads': [{'user_id': _user}]},
  ],
  'complaints': [
    {'id': 'c1', 'title': 'Kitchen sink is leaking and the cabinet below is wet', 'category': 'PLUMBING', 'status': 'IN_PROGRESS', 'created_at': _ago(2), 'rating': null, 'description': 'Since yesterday evening. The plumber should bring a new trap.', 'preferred_visit': 'Weekdays after 6 pm', 'complaint_attachments': [{'file_key': 'a'}, {'file_key': 'b'}]},
    {'id': 'c2', 'title': 'Lift stops between floors', 'category': 'LIFT', 'status': 'RESOLVED', 'created_at': _ago(20), 'rating': null, 'description': null, 'preferred_visit': null, 'complaint_attachments': const []},
  ],
  'complaint_comments': [
    {'id': 'm1', 'author_id': 'owner', 'body': 'The plumber comes tomorrow between 6 and 8 pm. Is someone at home?', 'status_change': 'IN_PROGRESS', 'file_keys': const [], 'created_at': _ago(1)},
    {'id': 'm2', 'author_id': _user, 'body': 'Yes, thank you.', 'status_change': null, 'file_keys': const [], 'created_at': _ago(1)},
  ],
  'org_settings': [
    {'upi_id': 'shreeganeshresidency@okhdfcbank', 'upi_qr_key': null, 'allow_partial_payments': true, 'razorpay_key_id': null},
  ],
  'payment_proofs': const [],
  'occupants': [
    {
      'name': 'Priyanka Raghunathan Deshmukh',
      'phone': '+919822010001',
      'email': 'priyanka.deshmukh@example.com',
      'permanent_address': '14, Laxmi Nivas, Station Road, Kothrud, Pune 411038',
      'occupation': 'Software engineer',
      'members_count': 3,
      'emergency_contact': {'name': 'Raghunathan Deshmukh', 'phone': '+919822010002'},
      'profile_submitted_at': _ago(30),
      'date_of_birth': '1992-03-14',
      'gender': 'F',
      'kyc_status': 'REJECTED',
      'kyc_reject_reason': 'The PAN photo is blurred, please upload it again.',
    },
  ],
  'occupant_documents': [
    {'id': 'd1', 'doc_type': 'AADHAAR', 'file_key': 'k1', 'file_name': 'aadhaar_front_and_back_scan.jpg', 'id_last4': '1234', 'status': 'APPROVED', 'created_at': _ago(30)},
    {'id': 'd2', 'doc_type': 'PAN', 'file_key': 'k2', 'file_name': 'pan.jpg', 'id_last4': '567F', 'status': 'REJECTED', 'created_at': _ago(30)},
    {'id': 'd3', 'doc_type': 'AGREEMENT', 'file_key': 'k3', 'file_name': 'agreement.pdf', 'id_last4': null, 'status': 'APPROVED', 'created_at': _ago(190)},
  ],
  'resident_invites': [
    {'id': 'f1', 'name': 'Raghunathan Deshmukh', 'family_relation': 'Father', 'phone': '+919822010002', 'accepted_at': null, 'revoked_at': null},
    {'id': 'f2', 'name': 'Asha', 'family_relation': null, 'phone': '+919822010003', 'accepted_at': _ago(3), 'revoked_at': null},
  ],
  'notifications': [
    {'id': 'x1', 'type': 'BILL', 'title': 'New bill ₹1,29,046', 'body': 'Due on 05 Dec. Pay before the grace days end.', 'data': {'invoice_id': 'bill0'}, 'read_at': null, 'created_at': _ago(1)},
    {'id': 'x2', 'type': 'COMPLAINT', 'title': 'Your complaint is in progress', 'body': null, 'data': {'complaint_id': 'c1'}, 'read_at': _ago(1), 'created_at': _ago(2)},
  ],
};

final _address = {'houseNo': '305, B Wing', 'street': 'Baner Road', 'colony': 'Baner', 'city': 'Pune', 'tehsil': 'Haveli', 'district': 'Pune', 'state': 'Maharashtra', 'policeStation': 'Chatushrungi', 'pincode': '411045'};

(int, Object?) _answer(Uri uri, String accept) {
  if (failEverything) return (503, const {'message': 'down'});
  final p = uri.path;
  if (p == '/auth/v1/token') return (200, _session()); // the Security page renews the session
  if (sampleOwner && p == '/rest/v1/rpc/dashboard_summary') return (200, ownerDashboard);
  if (sampleOwner && p.startsWith('/api/')) return (200, ownerApi(uri) ?? const <String, dynamic>{});
  if (p.startsWith('/rest/v1/')) {
    var rows = (sampleOwner ? ownerTables : _tables)[p.substring(9)] ?? const [];
    final q = uri.queryParameters;
    // the filters the screens rely on; everything else in the sample already belongs to this tenant
    bool keep(Map<String, dynamic> r, String k) {
      final f = q[k];
      if (f == null || !r.containsKey(k)) return true;
      if (f.startsWith('eq.')) return '${r[k]}' == f.substring(3);
      if (f.startsWith('neq.')) return '${r[k]}' != f.substring(4);
      if (f.startsWith('in.(')) return f.substring(4, f.length - 1).split(',').map((v) => v.replaceAll('"', '')).contains('${r[k]}');
      return true;
    }

    final filters = [
      'id', 'status', 'doc_type',
      if (sampleOwner) ...['kyc_status', 'kind', 'flat_id', 'property_id', 'invoice_id', 'complaint_id'],
    ];
    rows = [for (final r in rows) if (filters.every((k) => keep(r, k))) r];
    if (accept.contains('vnd.pgrst.object')) return rows.isEmpty ? (406, const {'message': 'no rows', 'code': 'PGRST116', 'details': '0 rows'}) : (200, rows.first);
    return (200, rows);
  }
  return (200, switch (p) {
    '/api/me' => {
        'onboarded': true,
        'role': 'RESIDENT',
        'name': 'Priyanka Raghunathan Deshmukh',
        'email': 'priyanka.deshmukh@example.com',
        'phone': '+919822010001',
        'organization': {'name': 'Shree Ganesh Residency Rentals', 'brand': 'Shree Ganesh Residency'},
      },
    '/api/resident/owner' => {'name': 'Ramesh Patil', 'phone': '+919822010009', 'organization': 'Shree Ganesh Residency Rentals'},
    '/api/resident/rent-agreement' => {
        'flat': 'B Wing-305 · Shree Ganesh Residency',
        'propertyAddress': 'Baner Road, Baner, Pune 411045',
        'prefill': {'name': 'Priyanka Raghunathan Deshmukh', 'phone': '+919822010001'},
        'agreement': {
          'id': 'agr1',
          'status': 'WAITING_TENANT',
          'ownerPart': {
            'owner': {'name': 'Ramesh Patil'},
            'terms': {'startDate': _day(-5), 'months': 11, 'rent': 125000, 'deposit': 375000, 'noticeMonths': 1, 'lockInMonths': 6, 'dueDay': 5},
          },
          'tenantPart': null,
        },
      },
    '/api/resident/police-verification' => {
        'prefill': {'name': 'Priyanka Raghunathan Deshmukh', 'phone': '+919822010001', 'flat': '305', 'address': 'Baner Road', 'city': 'Pune', 'state': 'Maharashtra', 'pincode': '411045'},
        'application': {
          'status': policeStatus,
          'submittedAt': _ago(4),
          'rejectReason': 'The photo is not clear',
          'certificateKey': 'cert',
          'photoKey': 'p',
          'idDocKey': 'i',
          'details': {
            'personal': {'firstName': 'Priyanka', 'middleName': 'Raghunathan', 'lastName': 'Deshmukh', 'relationType': 'D_O', 'relativeName': 'Raghunathan Deshmukh', 'mobile': '+919822010001', 'dateOfBirth': '1992-03-14', 'gender': 'F', 'occupation': 'Service', 'purpose': 'RESIDENTIAL'},
            'present': _address,
            'previous': null,
            'permanent': _address,
            'idType': 'DRIVING_LICENCE',
            'idLast4': '1234',
            'family': [
              {'firstName': 'Raghunathan', 'lastName': 'Deshmukh', 'relationship': 'Father', 'dateOfBirth': '1960-01-01', 'mobile': null, 'idType': null, 'idLast4': null},
            ],
          },
        },
      },
    _ => const <String, dynamic>{},
  });
}
