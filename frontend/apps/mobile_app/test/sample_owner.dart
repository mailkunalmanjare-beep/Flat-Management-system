/// MOB-03: the made-up owner of the same building as the sample tenant, for `sample_server.dart`.
/// Long names and large amounts on purpose: they show what does not fit.
library;

String _ago(int days) => DateTime.now().toUtc().subtract(Duration(days: days)).toIso8601String();
String _day(int days) => DateTime.now().add(Duration(days: days)).toIso8601String().substring(0, 10);
String _month(int back) {
  final n = DateTime.now(), m = DateTime(n.year, n.month - back);
  return '${m.year}-${m.month.toString().padLeft(2, '0')}';
}

const _property = {'id': 'prop1', 'name': 'Shree Ganesh Residency'};
const _property2 = {'id': 'prop2', 'name': 'Lake View Towers Phase 2'};
const _wing = {'id': 'blockB', 'name': 'B Wing'};
const _people = ['Priyanka Raghunathan Deshmukh', 'Mohammed Irfan Shaikh', 'Asha Kulkarni', 'Venkata Subramaniam Iyer', 'Rahul Sharma'];

/// Floors 3 to 1 with four flats each in B Wing, and a shop without a block.
final _flats = [
  for (var f = 3; f > 0; f--)
    for (var n = 1; n < 5; n++)
      {
        'id': 'flat$f$n',
        'property_id': 'prop1',
        'block_id': 'blockB',
        'number': '${f}0$n',
        'floor': f,
        'type': n == 4 ? '3BHK' : '2BHK',
        'area_sqft': 1125.5,
        'status': n == 4
            ? 'VACANT'
            : n == 3 && f == 1
            ? 'MAINTENANCE'
            : 'OCCUPIED',
        'reminders_enabled': true,
        'reminder_offsets': const [-3, 0, 3],
        'properties': _property,
        'blocks': _wing,
      },
  {
    'id': 'shop1',
    'property_id': 'prop1',
    'block_id': null,
    'number': 'Shop 1 (road side)',
    'floor': 0,
    'type': 'SHOP',
    'area_sqft': 300,
    'status': 'VACANT',
    'reminders_enabled': false,
    'reminder_offsets': null,
    'properties': _property,
    'blocks': null,
  },
];

Map<String, dynamic> _flatOf(String id) => _flats.firstWhere((f) => f['id'] == id);

final _lease = {
  'id': 'lease1',
  'flat_id': 'flat31',
  'occupant_id': 'occ0',
  'monthly_rent': 125000,
  'deposit_amount': 375000,
  'due_day': 5,
  'grace_days': 5,
  'rent_increase_pct': 7.5,
  'start_date': _day(-320),
  'end_date': _day(12),
  'ended_on': null,
  'status': 'ACTIVE',
  'occupants': {'name': _people[0], 'phone': '+919822010001'},
  'flats': _flatOf('flat31'),
  'deposits': {
    'id': 'dep1',
    'amount': 375000,
    'received': 250000,
    'refunded': 0,
    'status': 'PARTIAL',
    'deductions': const [{'label': 'Painting', 'amount': 12500}],
  },
};

Map<String, dynamic> _bill(int i, String status, num paid) => {
  'id': 'inv$i',
  'invoice_no': 'INV/2026/00${40 - i}',
  'kind': i == 3 ? 'ADHOC' : 'MONTHLY',
  'period': i == 3 ? null : _month(i),
  'issue_date': '${_month(i)}-01',
  'due_date': '${_month(i)}-05',
  'grace_days': 5,
  'total': 129046,
  'discount': 0,
  'amount_paid': paid,
  'status': status,
  'cancel_reason': status == 'CANCELLED' ? 'Billed twice by mistake' : null,
  'flat_id': 'flat31',
  'occupant_id': 'occ0',
  'flats': _flatOf('flat31'),
  'occupants': {'name': _people[0], 'phone': '+919822010001'},
};

const _address = {
  'houseNo': '305, B Wing',
  'street': 'Baner Road',
  'colony': 'Baner',
  'city': 'Pune',
  'tehsil': 'Haveli',
  'district': 'Pune',
  'state': 'Maharashtra',
  'pincode': '411045',
};
final _terms = {
  'startDate': _day(-5),
  'endDate': _day(330),
  'months': 11,
  'rent': 125000,
  'deposit': 375000,
  'purpose': 'RESIDENTIAL',
  'noticeMonths': 1,
  'lockInMonths': 6,
  'maintenance': 'INCLUDED',
};
const _person = {
  'name': 'Ramesh Chandrakant Patil',
  'mobile': '+919822010009',
  'email': 'ramesh.patil@example.com',
  'address': 'Laxmi Nivas, Station Road, Kothrud, Pune 411038',
  'aadhaarKey': 'a',
  'photoKey': 'p',
};

String _home(int i) => i == 2 ? 'flat31' : 'flat3${i == 0 ? 1 : i == 4 ? 4 : i == 3 ? 3 : 2}';

final ownerTables = <String, List<Map<String, dynamic>>>{
  'properties': [
    {
      ..._property,
      'address': 'Baner Road',
      'city': 'Pune',
      'state': 'Maharashtra',
      'pincode': '411045',
      'flats': [for (final f in _flats) {'status': f['status']}],
    },
    {..._property2, 'address': null, 'city': 'Navi Mumbai', 'state': 'Maharashtra', 'pincode': null, 'flats': const []},
  ],
  'blocks': [_wing],
  'flats': _flats,
  'v_flat_balance': [
    {'flat_id': 'flat31', 'property_id': 'prop1', 'due': 229092, 'overdue': 129046, 'next_due_date': _day(5)},
    {'flat_id': 'flat32', 'property_id': 'prop1', 'due': 18500, 'overdue': 0, 'next_due_date': _day(5)},
  ],
  'v_defaulters': [
    {
      'flat_id': 'flat31',
      'flat_number': '301',
      'occupant_name': _people[0],
      'occupant_phone': '+919822010001',
      'amount': 129046,
      'days_overdue': 37,
      'property_id': 'prop1',
    },
    {'flat_id': 'flat22', 'flat_number': '202', 'occupant_name': _people[1], 'occupant_phone': null, 'amount': 18500, 'days_overdue': 4, 'property_id': 'prop1'},
  ],
  'leases': [
    _lease,
    {
      ..._lease,
      'id': 'lease0',
      'status': 'ENDED',
      'occupants': {'name': _people[2], 'phone': null},
      'start_date': _day(-900),
      'ended_on': _day(-330),
      'monthly_rent': 98000,
    },
  ],
  'occupants': [
    for (final (i, name) in _people.indexed)
      {
        'id': 'occ$i',
        'name': name,
        'phone': i == 2 ? null : '+91982201000$i',
        'email': i == 1 ? 'mohammed.irfan.shaikh@example.com' : null,
        'kind': i == 2 ? 'FAMILY' : 'TENANT',
        'status': 'ACTIVE',
        'flat_id': _home(i),
        'kyc_status': const ['SUBMITTED', 'APPROVED', 'NOT_SUBMITTED', 'REJECTED', 'NOT_SUBMITTED'][i],
        'kyc_reviewed_at': _ago(20),
        'kyc_reject_reason': 'The PAN photo is blurred, please upload it again.',
        'profile_submitted_at': _ago(3),
        'date_of_birth': '1992-03-14',
        'gender': 'F',
        'occupation': 'Software engineer',
        'permanent_address': '14, Laxmi Nivas, Station Road, Kothrud, Pune 411038',
        'members_count': 3,
        'emergency_contact': {'name': 'Raghunathan Deshmukh', 'phone': '+919822010002'},
        'created_at': _ago(300 - i),
        'flats': _flatOf(_home(i)),
        'leases': i == 4 ? const [] : [_lease],
        'invoices': i == 0 ? [_bill(0, 'UNPAID', 0)] : const [],
      },
  ],
  'occupant_documents': [
    for (final (i, d) in const ['AADHAAR', 'PAN', 'AGREEMENT'].indexed)
      {
        'id': 'doc$i',
        'doc_type': d,
        'file_key': 'k$i.jpg',
        'file_name': '${d.toLowerCase()}_front_and_back_scan.jpg',
        'id_last4': i == 2 ? null : '1234',
        'status': const ['PENDING', 'REJECTED', 'APPROVED'][i],
        'created_at': _ago(30),
        'occupants': {'name': _people[0]},
      },
  ],
  'flat_charges': [
    {
      'id': 'ch1',
      'charge_type': 'MAINTENANCE',
      'calc': 'FIXED',
      'rate': 3500,
      'label': 'Society maintenance and common area electricity',
      'active_from': _day(-300),
      'active_to': null,
    },
    {'id': 'ch2', 'charge_type': 'WATER', 'calc': 'PER_UNIT', 'rate': 45.5, 'label': null, 'active_from': _day(-300), 'active_to': _day(60)},
  ],
  'invoices': [_bill(0, 'PARTIAL', 29046), _bill(1, 'OVERDUE', 0), _bill(2, 'PAID', 129046), _bill(3, 'CANCELLED', 0), _bill(4, 'PAID', 129046)],
  'invoice_items': const [
    {'charge_type': 'RENT', 'description': 'Rent', 'qty': 1, 'rate': 125000, 'amount': 125000},
    {'charge_type': 'MAINTENANCE', 'description': 'Society maintenance and common area electricity', 'qty': 1, 'rate': 3500, 'amount': 3500},
    {'charge_type': 'WATER', 'description': 'Water', 'qty': 12, 'rate': 45.5, 'amount': 546},
  ],
  'payments': [
    for (var k = 0; k < 4; k++)
      {
        'id': 'pay$k',
        'invoice_id': 'inv$k',
        'flat_id': 'flat31',
        'type': k == 3 ? 'REVERSAL' : 'INVOICE',
        'amount': 129046,
        'mode': k.isEven ? 'UPI' : 'BANK',
        'source': 'MANUAL',
        'paid_at': '${_month(k)}-04T10:15:00Z',
        'receipt_no': k == 3 ? null : 'RCT/2026/00${30 - k}',
        'reverses_payment_id': k == 3 ? 'pay2' : null,
        'flats': _flatOf('flat31'),
      },
  ],
  'payment_proofs': [
    {
      'id': 'proof1',
      'status': 'PENDING',
      'amount': 129046,
      'utr': '412345678901',
      'file_key': 's',
      'created_at': _ago(1),
      'invoice_id': 'inv1',
      'deposit_id': null,
      'ai_read': const {'utr': '412345678901', 'amount': 129046, 'payeeUpi': 'someoneelse@okhdfcbank'},
      'ai_flags': const ['PAYEE_MISMATCH', 'DATE_OLD'],
      'occupants': {'name': _people[0], 'phone': '+919822010001'},
      'flats': _flatOf('flat31'),
      'invoices': {'invoice_no': 'INV/2026/0039', 'period': _month(1), 'kind': 'MONTHLY'},
    },
    {
      'id': 'proof2',
      'status': 'PENDING',
      'amount': 25000,
      'utr': '998877665544',
      'file_key': 's',
      'created_at': _ago(0),
      'invoice_id': null,
      'deposit_id': 'dep1',
      'ai_read': const {'utr': '998877665544'},
      'ai_flags': const [],
      'occupants': {'name': _people[1], 'phone': null},
      'flats': _flatOf('flat32'),
      'invoices': null,
    },
  ],
  'expenses': [
    {
      'id': 'ex1',
      'property_id': 'prop1',
      'category': 'REPAIR',
      'amount': 148750.5,
      'expense_date': _day(-1),
      'vendor_name': 'Sai Krupa Plumbing & Electrical Works',
      'note': null,
      'bill_key': 'b',
      'properties': _property,
    },
    {'id': 'ex2', 'property_id': 'prop1', 'category': 'SALARY', 'amount': 12000, 'expense_date': _day(-2), 'vendor_name': null, 'note': null, 'bill_key': null, 'properties': _property},
  ],
  'complaints': [
    {
      'id': 'c1',
      'flat_id': 'flat31',
      'title': 'Kitchen sink is leaking and the cabinet below is wet',
      'category': 'PLUMBING',
      'priority': 'URGENT',
      'status': 'OPEN',
      'created_at': _ago(2),
      'description': 'Since yesterday evening. The plumber should bring a new trap.',
      'preferred_visit': 'Weekdays after 6 pm',
      'flats': _flatOf('flat31'),
      'properties': _property,
    },
    {
      'id': 'c2',
      'flat_id': null,
      'title': 'Lift stops between floors',
      'category': 'LIFT',
      'priority': 'MEDIUM',
      'status': 'RESOLVED',
      'created_at': _ago(20),
      'description': null,
      'preferred_visit': null,
      'flats': null,
      'properties': _property,
    },
  ],
  'complaint_comments': [
    {'id': 'm1', 'complaint_id': 'c1', 'body': 'Please come after 6 pm, nobody is at home before.', 'internal': false, 'status_change': null, 'created_at': _ago(1)},
    {'id': 'm2', 'complaint_id': 'c1', 'body': 'Plumber asks ₹1,500 for the visit.', 'internal': true, 'status_change': null, 'created_at': _ago(0)},
  ],
  'complaint_attachments': const [
    {'complaint_id': 'c1', 'file_key': 'a'},
    {'complaint_id': 'c1', 'file_key': 'b'},
  ],
  'notices': [
    {
      'id': 'n1',
      'title': 'Water supply will be closed on Sunday for tank cleaning',
      'body': 'The overhead tanks of all wings are cleaned on Sunday from 10 am to 4 pm. Please store enough water.',
      'audience': 'PROPERTY',
      'channels': const ['PUSH', 'SMS', 'WHATSAPP'],
      'published_at': _ago(0),
    },
  ],
  'message_logs': [
    {
      'id': 'ml1',
      'channel': 'WHATSAPP',
      'recipient': '+919822010001',
      'template': 'RENT_REMINDER_OVERDUE',
      'status': 'FAILED',
      'body': 'Rent is overdue',
      'error': 'The number is not on WhatsApp',
      'created_at': _ago(0),
    },
    {'id': 'ml2', 'channel': 'SMS', 'recipient': '+919822010003', 'template': 'RENT_REMINDER', 'status': 'DELIVERED', 'body': null, 'error': null, 'created_at': _ago(1)},
  ],
  'resident_invites': [
    for (final i in [0, 2])
      {
        'id': 'i$i',
        'name': _people[i],
        'relation': i == 0 ? 'PRIMARY' : 'FAMILY',
        'phone': '+91982201000${i + 1}',
        'sent_count': 2,
        'created_at': _ago(40),
        'accepted_at': i == 0 ? _ago(39) : null,
        'revoked_at': null,
        'locked_until': null,
        'flats': _flatOf('flat31'),
        'occupants': {'name': _people[0]},
      },
  ],
  'lease_requests': [
    {
      'id': 'lr1',
      'type': 'RENEW',
      'requested_date': _day(400),
      'status': 'PENDING',
      'note': 'We would like to stay one more year with the same rent.',
      'decision_note': null,
      'created_at': _ago(2),
      'flats': _flatOf('flat31'),
      'users': {'name': _people[0]},
    },
    {
      'id': 'lr2',
      'type': 'VACATE',
      'requested_date': _day(30),
      'status': 'APPROVED',
      'note': null,
      'decision_note': 'Handover on the last day, 11 am',
      'created_at': _ago(9),
      'flats': _flatOf('flat32'),
      'users': {'name': _people[1]},
    },
  ],
  'police_verifications': [
    for (final (i, s) in const ['APPROVED', 'SUBMITTED'].indexed)
      {
        'id': 'pv$i',
        'status': s,
        'reject_reason': null,
        'submitted_at': _ago(9 - i),
        'reviewed_at': _ago(2),
        'certificate_key': i == 0 ? 'cert.pdf' : null,
        'owner_seen_at': null,
        'occupants': {'name': _people[i], 'phone': '+91982201000$i'},
        'flats': _flatOf(_home(i)),
        'details': const {
          'personal': {
            'firstName': 'Priyanka',
            'middleName': 'Raghunathan',
            'lastName': 'Deshmukh',
            'relativeName': 'Raghunathan Deshmukh',
            'mobile': '+919822010001',
            'dateOfBirth': '1992-03-14',
            'occupation': 'Service',
          },
          'present': _address,
          'previous': null,
          'permanent': _address,
          'family': [{'firstName': 'Raghunathan', 'relationship': 'Father'}],
        },
      },
  ],
  'rent_agreements': [
    for (final (i, s) in const ['REGISTERED', 'WAITING_TENANT', 'REJECTED'].indexed)
      {
        'id': 'ra$i',
        'flat_id': _home(i == 2 ? 3 : i),
        'status': s,
        'fix_by': s == 'REJECTED' ? 'OWNER' : null,
        'reject_reason': s == 'REJECTED' ? 'The electricity bill is older than three months' : null,
        'sent_at': _ago(12 - i),
        'owner_seen_at': null,
        'agreement_key': i == 0 ? 'agreement.pdf' : null,
        'occupants': {'name': _people[i == 2 ? 3 : i], 'phone': '+91982201000$i'},
        'flats': _flatOf(_home(i == 2 ? 3 : i)),
        'owner_part': {
          'owner': _person,
          'witness': _person,
          'terms': _terms,
          'property': const {'proofType': 'SALE_DEED', 'ownershipKey': 'o', 'electricityKey': 'e'},
        },
        'tenant_part': i == 1 ? null : const {'tenant': _person, 'witness': _person},
      },
  ],
  'org_settings': const [
    {
      'due_day': 5,
      'lead_days': 5,
      'grace_days': 5,
      'late_fee_type': 'PERCENT',
      'late_fee_value': 2,
      'reminder_offsets': [-3, 0, 3, 7],
      'invoice_prefix': 'INV',
      'receipt_prefix': 'RCT',
      'upi_id': 'shreeganeshresidency@okhdfcbank',
      'upi_qr_key': null,
      'bank_details': {'accountName': 'Ramesh Chandrakant Patil', 'bankName': 'State Bank of India'},
      'reminders_enabled': true,
      'allow_partial_payments': true,
      'brand_name': 'Shree Ganesh Residency',
      'logo_key': 'logo',
    },
  ],
  'organizations': [
    {'id': 'org1', 'name': 'Shree Ganesh Residency Rentals', 'plan_code': 'PRO', 'plan_valid_till': _day(200), 'status': 'ACTIVE'},
  ],
  'plans': const [
    {'code': 'FREE', 'name': 'Free', 'price_per_flat': 0, 'max_flats': 10, 'monthly_messages': 50, 'plan_features': []},
    {
      'code': 'PRO',
      'name': 'Professional',
      'price_per_flat': 49,
      'max_flats': null,
      'monthly_messages': 2000,
      'plan_features': [{'feature': 'WHATSAPP'}, {'feature': 'REPORTS'}],
    },
  ],
  'audit_logs': [
    {
      'at': _ago(0),
      'entity': 'invoices',
      'action': 'UPDATE',
      'before': const {'status': 'UNPAID', 'amount_paid': 0, 'late_fee': 0},
      'after': const {'status': 'PARTIAL', 'amount_paid': 29046, 'late_fee': 2500},
    },
    {
      'at': _ago(1),
      'entity': 'flat_charges',
      'action': 'INSERT',
      'before': null,
      'after': const {'rate': 3500, 'label': 'Society maintenance and common area electricity'},
    },
  ],
  'announcements': const [
    {'id': 'an1', 'message': 'The website is slow on Saturday between 11 pm and 1 am because of maintenance.'},
  ],
  'announcement_dismissals': const [],
};

final ownerDashboard = {
  'flats': 13,
  'occupied': 8,
  'properties': 2,
  'collected': 1276546,
  'billed': 1545200,
  'pending': 268654,
  'overdue': 147546,
  'overdueFlats': 2,
  'expenses': 160750.5,
  'openComplaints': const {'HIGH': 1, 'MEDIUM': 2},
  'leasesEnding30': 1,
  'byMonth': [for (var k = 11; k >= 0; k--) {'month': _month(k), 'collected': k == 7 ? 0 : 900000 + k * 37000}],
};

/// Answers of the Spring API; null = `{}`.
Object? ownerApi(Uri uri) {
  final ready = uri.queryParameters['flatId'] == 'flat31'; // the owner's details are saved already
  return switch (uri.path) {
    '/api/me' => const {
      'onboarded': true,
      'role': 'OWNER_ADMIN',
      'name': 'Ramesh Chandrakant Patil',
      'email': 'ramesh.patil@example.com',
      'phone': '+919822010009',
      'organization': {'name': 'Shree Ganesh Residency Rentals', 'brand': 'Shree Ganesh Residency'},
    },
    '/api/settings/razorpay' => const {'connected': false, 'webhookPath': '/api/v1/webhooks/razorpay/org1'},
    '/api/rent-agreements/profile' => const {
      'owner': _person,
      'witness': _person,
      'propertyDocs': {
        'prop1': {'proofType': 'SALE_DEED', 'ownershipKey': 'o', 'electricityKey': 'e'},
      },
    },
    '/api/rent-agreements/prefill' => {
      'flat': 'B Wing-301 · Shree Ganesh Residency',
      'propertyId': 'prop1',
      'propertyAddress': 'Baner Road, Baner, Pune 411045',
      'areaSqft': 1125.5,
      'tenant': {'name': _people[0], 'phone': '+919822010001', 'email': null},
      'lease': _terms,
      'profile': ready ? const {'owner': _person, 'witness': _person} : null,
      'propertyDocs': ready ? const {'proofType': 'SALE_DEED'} : null,
      'open': null,
    },
    final p when p.startsWith('/api/reports/') => {
      'columns': const ['Property', 'Flat', 'Tenant', 'Period', 'Billed', 'Collected', 'Balance'],
      'moneyColumns': const [4, 5, 6],
      'rows': [
        for (var i = 0; i < 4; i++) ['Shree Ganesh Residency', 'B Wing-30${i + 1}', _people[i], _month(0), 129046, i * 25000, 129046 - i * 25000],
      ],
    },
    _ => null,
  };
}
