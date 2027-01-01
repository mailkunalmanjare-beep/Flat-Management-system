// Port of mobile_app/test/sample_owner.dart: the made-up owner of the same building as the sample tenant.
// Long names and large amounts on purpose: they show what does not fit.
import { addDays, isoDate, today } from '../core/format';
import type { Rec } from '../core/money';
import { CARETAKER } from './caretaker';

const range = (a: number, b: number) => Array.from({ length: b - a }, (_, i) => a + i);
const _ago = (days: number) => new Date(Date.now() - days * 864e5).toISOString(), _day = (days: number) => addDays(today(), days);
const _month = (back: number) => { const n = new Date(); return isoDate(new Date(n.getFullYear(), n.getMonth() - back, 1)).slice(0, 7); };

const _property = {'id': 'prop1', 'name': 'Shree Ganesh Residency'};
const _property2 = {'id': 'prop2', 'name': 'Lake View Towers Phase 2'};
const _wing = {'id': 'blockB', 'name': 'B Wing'};
const _people = ['Priyanka Raghunathan Deshmukh', 'Mohammed Irfan Shaikh', 'Asha Kulkarni', 'Venkata Subramaniam Iyer', 'Rahul Sharma'];

/// Floors 3 to 1 with four flats each in B Wing, and a shop without a block.
const _flats: Rec[] = [
  ...[3, 2, 1].flatMap((f) => [
    ...range(1, 5).map((n) => (
      {
        'id': `flat${f}${n}`,
        'property_id': 'prop1',
        'block_id': 'blockB',
        'number': `${f}0${n}`,
        'floor': f,
        'type': n == 4 ? '3BHK' : '2BHK',
        'area_sqft': 1125.5,
        'status': n == 4
            ? 'VACANT'
            : n == 3 && f == 1
            ? 'MAINTENANCE'
            : 'OCCUPIED',
        'reminders_enabled': true,
        'reminder_offsets': [-3, 0, 3],
        'properties': _property,
        'blocks': _wing,
      }))]),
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

/** Light bills: one meter read this month, the others last month, the rest never. */
const _meter = (flat: string, reading: number, units: number | null, on: string, i: number | string = 0, status = 'UNPAID'): Rec => ({ id: `mr-${flat}-${i}`, flat_id: flat, read_on: on, reading, units, rate: units ? 8.5 : null, amount: units ? units * 8.5 : null, photo_key: units ? 'm' : null, invoices: units ? { id: 'inv0', invoice_no: 'INV/2026/0041', status, total: units * 8.5, amount_paid: status === 'PAID' ? units * 8.5 : 0 } : null });
/** Newest first; the oldest one only starts the count. */
const _history = (flat: string, reading: number, used: number[], from: number, status: string): Rec[] => [...used, null].map((u, i) => { const r = _meter(flat, reading, u, `${_month(from + i)}-01`, i, i ? 'PAID' : status); reading -= u ?? 0; return r; });
const _meters: Rec[] = [..._history('flat31', 1365.5, [125.5, 118, 131, 96, 102], 0, 'UNPAID'), ..._history('flat32', 8412, [96, 104, 88, 110], 1, 'OVERDUE'), ..._history('flat33', 530, [], 1, 'PAID')];
for (const f of _flats) f.meter_readings = _meters.filter((m) => m.flat_id === f.id);

const _flatOf = (id: string): Rec => _flats.find((f) => f.id === id)!;

const _lease = {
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
    'deductions': [{'label': 'Painting', 'amount': 12500}],
  },
};

const _bill = (i: number, status: string, paid: number): Rec => ({
  'id': `inv${i}`,
  'invoice_no': `INV/2026/00${40 - i}`,
  'kind': i == 3 ? 'ADHOC' : 'MONTHLY',
  'period': i == 3 ? null : _month(i),
  'issue_date': `${_month(i)}-01`,
  'due_date': `${_month(i)}-05`,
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
});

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
const _terms = {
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

const _home = (i: number): string => i == 2 ? 'flat31' : `flat3${i == 0 ? 1 : i == 4 ? 4 : i == 3 ? 3 : 2}`;

type Tables = Record<string, Rec[]>;
export const ownerTables: Tables = {
  'properties': [
    {
      ..._property,
      'address': 'Baner Road',
      'city': 'Pune',
      'state': 'Maharashtra',
      'pincode': '411045',
      'flats': _flats.map((f) => ({ status: f.status })),
      // the owner's main meter: 480 units last month, of which the tenants used 125.5
      'main_meter': true,
      'main_meter_readings': [{ id: 'mm2', reading: 20480, units: 480, read_on: `${_month(0)}-01` }, { id: 'mm1', reading: 20000, units: null, read_on: `${_month(1)}-01` }],
    },
    {..._property2, 'address': null, 'city': 'Navi Mumbai', 'state': 'Maharashtra', 'pincode': null, 'flats': [], 'main_meter': false, 'main_meter_readings': []},
  ],
  'blocks': [{..._wing, 'property_id': 'prop1'}],
  'flats': _flats,
  'meter_readings': _meters,
  'v_flat_balance': [
    {'flat_id': 'flat31', 'property_id': 'prop1', 'due': 229092, 'overdue': 129046, 'next_due_date': _day(5)},
    {'flat_id': 'flat32', 'property_id': 'prop1', 'due': 18500, 'overdue': 0, 'next_due_date': _day(5)},
  ],
  'v_advance': [{'flat_id': 'flat33', 'left_amount': 250000}],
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
    ...[1, 3].map((i) => ({ ..._lease, 'id': `lease${i + 1}`, 'flat_id': _home(i), 'occupant_id': `occ${i}`, 'end_date': _day(45), 'occupants': {'name': _people[i], 'phone': `+91982201000${i}`}, 'flats': _flatOf(_home(i)) })),
  ],
  'occupants': [
    ..._people.map((name, i) => (
      {
        'id': `occ${i}`,
        'name': name,
        'phone': i == 2 ? null : `+91982201000${i}`,
        'email': i == 1 ? 'mohammed.irfan.shaikh@example.com' : null,
        'kind': i == 2 ? 'FAMILY' : 'TENANT',
        'status': 'ACTIVE',
        'flat_id': _home(i),
        'kyc_status': ['SUBMITTED', 'APPROVED', 'NOT_SUBMITTED', 'REJECTED', 'NOT_SUBMITTED'][i],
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
        'leases': i == 4 ? [] : [_lease],
        'invoices': i == 0 ? [_bill(0, 'UNPAID', 0)] : [],
      })),
  ],
  'occupant_documents': [
    ...['AADHAAR', 'PAN', 'AGREEMENT'].map((d, i) => (
      {
        'id': `doc${i}`,
        'doc_type': d,
        'file_key': `k${i}.jpg`,
        'file_name': `${d.toLowerCase()}_front_and_back_scan.jpg`,
        'id_last4': i == 2 ? null : '1234',
        'status': ['PENDING', 'REJECTED', 'APPROVED'][i],
        'created_at': _ago(30),
        'occupants': {'name': _people[0]},
      })),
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
  'invoice_items': [
    {'charge_type': 'RENT', 'description': 'Rent', 'qty': 1, 'rate': 125000, 'amount': 125000},
    {'charge_type': 'MAINTENANCE', 'description': 'Society maintenance and common area electricity', 'qty': 1, 'rate': 3500, 'amount': 3500},
    {'charge_type': 'WATER', 'description': 'Water', 'qty': 12, 'rate': 45.5, 'amount': 546},
  ],
  'caretakers': [{ 'id': CARETAKER.id, 'name': CARETAKER.name, 'phone': CARETAKER.phone, 'propertyIds': ['prop1'], 'lastLoginAt': _ago(0), 'createdAt': _ago(40) }],
  'users': [{ 'id': CARETAKER.id, 'name': CARETAKER.name, 'role': 'CARETAKER' }],
  'room_photos': [['IN', 'WALLS'], ['IN', 'FAN'], ['IN', 'TAPS'], ['OUT', 'WALLS']].map(([stage, place]) => ({ 'id': `${stage}-${place}`, 'lease_id': 'lease0', 'occupant_id': 'occ0', stage, place, 'file_key': `room/${place}/${stage}`, 'created_at': _ago(stage === 'IN' ? 190 : 0) })),
  'payments': [
    ...range(0, 4).map((k) => (
      {
        'id': `pay${k}`,
        'invoice_id': `inv${k}`,
        'flat_id': 'flat31',
        'type': k == 3 ? 'REVERSAL' : 'INVOICE',
        'amount': 129046,
        'mode': k === 1 ? 'CASH' : k % 2 === 0 ? 'UPI' : 'BANK',
        'created_by': k === 1 ? CARETAKER.id : null,
        'source': 'MANUAL',
        'paid_at': `${_month(k)}-04T10:15:00Z`,
        'receipt_no': k == 3 ? null : `RCT/2026/00${30 - k}`,
        'reverses_payment_id': k == 3 ? 'pay2' : null,
        'flats': _flatOf('flat31'),
      })),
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
      'ai_read': {'utr': '412345678901', 'amount': 129046, 'payeeUpi': 'someoneelse@okhdfcbank'},
      'ai_flags': ['PAYEE_MISMATCH', 'DATE_OLD'],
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
      'ai_read': {'utr': '998877665544'},
      'ai_flags': [],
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
  'complaint_attachments': [
    {'complaint_id': 'c1', 'file_key': 'a'},
    {'complaint_id': 'c1', 'file_key': 'b'},
  ],
  'notices': [
    {
      'id': 'n1',
      'title': 'Water supply will be closed on Sunday for tank cleaning',
      'body': 'The overhead tanks of all wings are cleaned on Sunday from 10 am to 4 pm. Please store enough water.',
      'audience': 'PROPERTY',
      'channels': ['PUSH', 'SMS', 'WHATSAPP'],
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
    ...[0, 2].map((i) => (
      {
        'id': `i${i}`,
        'occupant_id': `occ${i}`,
        'name': _people[i],
        'relation': i == 0 ? 'PRIMARY' : 'FAMILY',
        'phone': `+91982201000${i + 1}`,
        'sent_count': 2,
        'created_at': _ago(40),
        'accepted_at': i == 0 ? _ago(39) : null,
        'revoked_at': null,
        'locked_until': null,
        'flats': _flatOf('flat31'),
        'occupants': {'name': _people[0]},
      })),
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
    ...['APPROVED', 'SUBMITTED'].map((s, i) => (
      {
        'id': `pv${i}`,
        'status': s,
        'reject_reason': null,
        'submitted_at': _ago(9 - i),
        'reviewed_at': _ago(2),
        'certificate_key': i == 0 ? 'cert.pdf' : null,
        'owner_seen_at': null,
        'occupants': {'name': _people[i], 'phone': `+91982201000${i}`},
        'flats': _flatOf(_home(i)),
        'details': {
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
      })),
  ],
  'rent_agreements': [
    ...['REGISTERED', 'WAITING_TENANT', 'REJECTED'].map((s, i) => (
      {
        'id': `ra${i}`,
        'flat_id': _home(i == 2 ? 3 : i),
        'status': s,
        'fix_by': s == 'REJECTED' ? 'OWNER' : null,
        'reject_reason': s == 'REJECTED' ? 'The electricity bill is older than three months' : null,
        'sent_at': _ago(12 - i),
        'owner_seen_at': null,
        'agreement_key': i == 0 ? 'agreement.pdf' : null,
        'occupants': {'name': _people[i == 2 ? 3 : i], 'phone': `+91982201000${i}`},
        'flats': _flatOf(_home(i == 2 ? 3 : i)),
        'owner_part': {
          'owner': _person,
          'witness': _person,
          'terms': _terms,
          'property': {'proofType': 'SALE_DEED', 'ownershipKey': 'o', 'electricityKey': 'e'},
        },
        'tenant_part': i == 1 ? null : {'tenant': _person, 'witness': _person},
      })),
  ],
  'org_settings': [
    {
      'electricity_rate': 8.5,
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
  'plans': [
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
      'before': {'status': 'UNPAID', 'amount_paid': 0, 'late_fee': 0},
      'after': {'status': 'PARTIAL', 'amount_paid': 29046, 'late_fee': 2500},
    },
    {
      'at': _ago(1),
      'entity': 'flat_charges',
      'action': 'INSERT',
      'before': null,
      'after': {'rate': 3500, 'label': 'Society maintenance and common area electricity'},
    },
  ],
  'announcements': [
    {'id': 'an1', 'message': 'The website is slow on Saturday between 11 pm and 1 am because of maintenance.'},
  ],
  'announcement_dismissals': [],
};

export const ownerDashboard: Rec = {
  'flats': 13,
  'occupied': 8,
  'properties': 2,
  'collected': 1276546,
  'billed': 1545200,
  'pending': 268654,
  'overdue': 147546,
  'overdueFlats': 2,
  'expenses': 160750.5,
  'openComplaints': {'HIGH': 1, 'MEDIUM': 2},
  'leasesEnding30': 1,
  'todo': {'late': ['flat31', 'flat22'], 'approve': 1, 'meters': 2},
  'byMonth': range(0, 12).map((i) => 11 - i).map((k) => ({'month': _month(k), 'collected': k == 7 ? 0 : 900000 + k * 37000})),
};

/** A copy that the demo may change. */
export const sampleOwner = (): Tables => ({ ...ownerTables, ...JSON.parse(JSON.stringify({ properties: ownerTables.properties, blocks: ownerTables.blocks, flats: ownerTables.flats, meter_readings: ownerTables.meter_readings, invoices: ownerTables.invoices, org_settings: ownerTables.org_settings })) });
let made = 0;
/** Adds, changes or deletes a property, block or flat in the sample, with the server's main refusals (property.ts). null = some other request. */
export function ownerSave(l: Tables, method: string, path: string, b: Rec = {}): Rec | null {
  if (/^\/(occupants\/[^/]+\/invite|invites\/[^/]+\/password)$/.test(path)) return { id: 'i1', appUrl: 'https://flatapp-resident.vercel.app', password: 'KMPT4827' };
  if (path === '/occupants/onboard') {
    const n = ++made, flat = l.flats.find((f) => f.id === b.flatId)!, all = [b, ...(b.people ?? [])], id = (i: number) => `new${n}-${i}`;
    flat.status = 'OCCUPIED';
    const lease = { ..._lease, id: 'lease-new' + n, flat_id: flat.id, occupant_id: id(0), household: b.household ?? null, monthly_rent: b.monthlyRent, deposit_amount: b.depositAmount, due_day: b.dueDay, grace_days: b.graceDays, rent_increase_pct: 0, start_date: b.startDate, end_date: b.endDate, occupants: { name: b.name, phone: b.phone }, flats: flat, deposits: { id: 'dep-new' + n, amount: b.depositAmount, received: 0, refunded: 0, status: 'PENDING', deductions: [] } };
    l.leases.push(lease);
    all.forEach((p, i) => {
      l.occupants.push({ id: id(i), name: p.name, phone: p.phone || null, email: p.email ?? null, kind: i && b.household === 'FAMILY' ? 'FAMILY' : 'TENANT', relation: p.relation ?? null, status: 'ACTIVE', flat_id: flat.id, kyc_status: 'NOT_SUBMITTED', occupation: p.occupation ?? null, permanent_address: p.permanentAddress ?? null, date_of_birth: p.dateOfBirth ?? null, emergency_contact: p.emergencyName ? { name: p.emergencyName, phone: p.emergencyPhone } : null, members_count: i ? 1 : all.length, created_at: new Date(Date.now() + i).toISOString(), flats: flat, leases: i ? [] : [lease], invoices: [] });
      (p.documents ?? []).forEach((d: Rec) => l.occupant_documents.push({ id: 'doc-new' + ++made, occupant_id: id(i), doc_type: d.docType, file_key: d.fileKey, file_name: d.fileName, status: 'APPROVED', created_at: new Date().toISOString(), occupants: { flat_id: flat.id, name: p.name } }));
    });
    return { occupantId: id(0), leaseId: lease.id };
  }
  if (b?.kind === 'FAMILY' && /^\/occupants(\/[^/]+)?$/.test(path)) { // a family member added or corrected later
    const id = path.split('/')[2] ?? 'member' + ++made, old = l.occupants.find((o) => o.id === id), row = { name: b.name, phone: b.phone || null, relation: b.relation ?? null, occupation: b.occupation || null, permanent_address: b.permanentAddress || null, date_of_birth: b.dateOfBirth ?? null, emergency_contact: b.emergencyName ? { name: b.emergencyName, phone: b.emergencyPhone } : null };
    if (old) Object.assign(old, row); else l.occupants.push({ id, ...row, kind: 'FAMILY', status: 'ACTIVE', flat_id: b.flatId, kyc_status: 'NOT_SUBMITTED', members_count: 1, created_at: new Date().toISOString(), flats: l.flats.find((f) => f.id === b.flatId), leases: [], invoices: [] });
    return { id };
  }
  if (method === 'DELETE' && /^\/occupants\/[^/]+$/.test(path)) { l.occupants = l.occupants.filter((o) => o.id !== path.split('/')[2]); return {}; }
  const room = /^\/leases\/([^/]+)\/room-photos$/.exec(path);
  if (room) { const id = 'room' + ++made; l.room_photos.push({ id, lease_id: room[1], stage: b.stage, place: b.place, file_key: b.fileKey, created_at: new Date().toISOString() }); return { id }; }
  if (path.startsWith('/room-photos/')) { l.room_photos = l.room_photos.filter((x) => x.id !== path.split('/')[2]); return {}; }
  if (path === '/settings/message-language') { l.org_settings[0].message_language = b.language; return {}; }
  if (path === '/notices/translate') return ({ en: { title: 'Water supply', body: 'There will be no water tomorrow from 10 to 2.' }, hi: { title: 'पानी की सूचना', body: 'कल 10 से 2 बजे तक पानी नहीं आएगा।' }, mr: { title: 'पाण्याची सूचना', body: 'उद्या 10 ते 2 पर्यंत पाणी येणार नाही.' } } as Rec)[b.to];
  if (path === '/settings/electricity-rate') { l.org_settings[0].electricity_rate = Number(b.rate); return {}; }
  if (path.startsWith('/meter-readings')) return meterSave(l, method, path, b);
  if (path === '/register/read') { // a register page as the AI would read it: two flats found, one to choose
    const free = l.flats.filter((f) => f.status === 'VACANT');
    return { rows: [
      { flatId: free[0]?.id ?? null, flat: free[0]?.number ?? '101', name: 'Suresh Jadhav', phone: '+919823011111', rent: 14000, deposit: 28000, startDate: '2024-06-01', family: [{ name: 'Sunita Jadhav', phone: '+919823011112', relation: 'Wife' }], notes: null },
      { flatId: free[1]?.id ?? null, flat: free[1]?.number ?? '102', name: 'Imran Shaikh', phone: '9823', rent: 12500, deposit: null, startDate: null, family: [], notes: 'Pays by UPI' },
      { flatId: null, flat: 'Room 9', name: 'Kavita More', phone: '+919823011113', rent: null, deposit: null, startDate: null, family: [], notes: null },
    ] };
  }
  if (path === '/register/import') return { results: b.rows.map(() => ({ ok: true })) };
  const main = path.match(/^\/properties\/([^/]+)\/main-meter$/);
  if (main) { l.properties.find((p) => p.id === main[1])!.main_meter = b.on; return {}; }
  if (path.startsWith('/main-meter-readings')) {
    const p = l.properties.find((x) => x.id === b.propertyId) ?? l.properties.find((x) => x.main_meter_readings?.some((m: Rec) => path.endsWith('/' + m.id)))!;
    if (method === 'DELETE') { p.main_meter_readings.shift(); return {}; }
    const last = b.newMeter ? null : p.main_meter_readings[0], units = last ? Number(b.reading) - last.reading : null;
    p.main_meter_readings.unshift({ id: 'mm' + ++made, reading: Number(b.reading), units, read_on: b.readOn });
    return { id: p.main_meter_readings[0].id, units };
  }
  const [, kind, id, bulk] = path.match(/^\/(properties|blocks|flats)(?:\/([^/]+))?(\/flats\/bulk)?$/) ?? [];
  if (!kind) return null;
  const old = l[kind].find((r) => r.id === id), inside = l.flats.filter((f) => f[kind === 'blocks' ? 'block_id' : 'property_id'] === id);
  const add = (table: string, r: Rec) => { const row = { id: 'new' + ++made, ...r }; l[table].push(row); return row; };
  const fields = (f: Rec, property: string, block: string | null, self?: string) => {
    const number = f.number.trim().toUpperCase();
    if (l.flats.some((x) => x.property_id === property && x.block_id === block && x.number === number && x.id !== self)) throw new Error(`Flat ${number} already exists here`);
    return { property_id: property, block_id: block, number, floor: f.floor, type: f.type, area_sqft: f.areaSqft ?? null, properties: l.properties.find((p) => p.id === property), blocks: l.blocks.find((x) => x.id === block) ?? null };
  };
  const newFlat = (f: Rec, property: string, block: string | null) => add('flats', { ...fields(f, property, block), status: 'VACANT', reminders_enabled: true, reminder_offsets: null });
  let out: Rec = {};
  if (bulk) {
    const name = b.newBlockName?.trim(), block = name ? (l.blocks.find((x) => x.property_id === id && x.name === name) ?? add('blocks', { name, property_id: id })).id : b.blockId;
    for (const f of b.flats) newFlat(f, id, block);
    out = { created: b.flats.length };
  } else if (method === 'DELETE') {
    if (kind === 'properties' && inside.length) throw new Error("Archive this property's flats first");
    if ((kind === 'flats' ? [old!] : inside).some((f) => f.status === 'OCCUPIED')) throw new Error('End the lease before deleting this flat');
    l[kind] = l[kind].filter((r) => r !== old);
    if (kind === 'blocks') l.flats = l.flats.filter((f) => f.block_id !== id);
  } else if (kind === 'flats') out = old ? Object.assign(old, fields(b, b.propertyId, b.blockId, id), { status: b.status ?? old.status }) : newFlat(b, b.propertyId, b.blockId);
  else {
    out = old ? Object.assign(old, b) : add(kind, b);
    if (b.photoKey !== undefined) out.photo_key = b.photoKey || null;
    if (kind === 'blocks') for (const f of inside) f.blocks = { id, name: b.name };
  }
  for (const p of l.properties) p.flats = l.flats.filter((f) => f.property_id === p.id).map((f) => ({ status: f.status }));
  return { id: out.id, created: out.created };
}
/** The server's rules of meter.ts, shortened. Every photo "shows" the next flat to read, 118 units further. */
function meterSave(l: Tables, method: string, path: string, b: Rec): Rec {
  const newest = (flat: string) => l.meter_readings.find((m) => m.flat_id === flat);
  if (path.endsWith('/scan')) {
    const f = l.flats.find((x) => x.status === 'OCCUPIED' && !newest(x.id)?.read_on.startsWith(_month(0))) ?? l.flats[0];
    return { flatId: f.id, reading: (newest(f.id)?.reading ?? 2000) + 118, problem: null };
  }
  let out: Rec = {};
  if (method === 'DELETE') l.meter_readings = l.meter_readings.filter((m) => !path.endsWith('/' + m.id));
  else {
    const last = b.newMeter ? null : newest(b.flatId), units = last ? Number(b.reading) - last.reading : null, lease = l.leases.some((x) => x.flat_id === b.flatId && x.status === 'ACTIVE');
    const amount = b.bill && lease && units ? Math.round(units * Number(b.rate) * 100) / 100 : null;
    l.meter_readings.unshift({ ..._meter(b.flatId, Number(b.reading), null, b.readOn, ++made), units, amount, rate: amount && Number(b.rate), photo_key: b.photoKey, invoices: amount && { id: 'inv0', invoice_no: 'INV/2026/0042', status: 'UNPAID', total: amount, amount_paid: 0 } });
    out = { id: l.meter_readings[0].id, invoiceId: amount && 'inv0', units, amount };
  }
  for (const f of l.flats) f.meter_readings = l.meter_readings.filter((m) => m.flat_id === f.id);
  return out;
}
/** Every report with the columns the server sends, for the months asked for. */
function report(name: string, q: Rec): Rec {
  const months = range(0, 60).map((i) => _month(i)).filter((m) => m >= String(q.from).slice(0, 7) && m <= String(q.to).slice(0, 7)).reverse();
  const got = (m: string) => 98000 + (Number(m.slice(5)) * 7919) % 46000, spent = (m: string) => 9000 + (Number(m.slice(5)) * 5311) % 31000, sum = (f: (m: string) => number) => months.reduce((n, m) => n + f(m), 0);
  switch (name) {
    case 'collection': return { columns: ['Date', 'Receipt', 'Flat', 'Paid by', 'Mode', 'Amount'], moneyColumns: [5], rows: months.flatMap((m, i) => [0.5, 0.3, 0.2].map((part, k) => [`${m}-0${k + 1}`, `RCT/2026/00${10 + i * 3 + k}`, `B Wing-30${k + 1}`, _people[k], ['UPI', 'CASH', 'BANK'][k], Math.round(got(m) * part)])) };
    case 'dues': return { columns: ['Flat', 'Occupant', 'Phone', 'Invoice', 'Due date', 'Days late', 'Balance'], moneyColumns: [6], rows: range(0, 4).map((i) => [`B Wing-30${i + 1}`, _people[i], `+91982201000${i + 1}`, `INV/2026/004${i}`, `${_month(0)}-05`, 20 - i * 4, [38500, 24000, 18500, 6200][i]]) };
    case 'expenses': return { columns: ['Category', 'Entries', 'Amount'], moneyColumns: [2], rows: [['REPAIR', 4, 0.42], ['SALARY', 2, 0.28], ['ELECTRICITY', 3, 0.18], ['CLEANING', 2, 0.12]].map(([c, n, part]) => [c, n, Math.round(sum(spent) * Number(part))]) };
    case 'income-expense': return { columns: ['Month', 'Collected', 'Expenses', 'Net'], moneyColumns: [1, 2, 3], rows: months.map((m) => [m, got(m), spent(m), got(m) - spent(m)]) };
    default: { let left = 0; return { columns: ['Date', 'Entry', 'Reference', 'Charged', 'Paid', 'Balance'], moneyColumns: [3, 4, 5], rows: months.flatMap((m, i) => [[`${m}-01`, 'Invoice', `INV/2026/00${30 + i}`, 18500, 0, (left += 18500)], [`${m}-04`, 'Payment · UPI', `RCT/2026/00${30 + i}`, 0, 15000, (left -= 15000)]]) }; }
  }
}
/// Answers of the Spring API; null = `{}`.
export function ownerApi(path: string, q: Rec): Rec | null {
  const ready = q.flatId === 'flat31'; // the owner's details are saved already
  if (path.startsWith('/reports/')) return report(path.slice(9), q);
  return ({
    '/me': {
      'onboarded': true,
      'role': 'OWNER_ADMIN',
      'name': 'Ramesh Chandrakant Patil',
      'email': 'ramesh.patil@example.com',
      'phone': '+919822010009',
      'organization': {'name': 'Shree Ganesh Residency Rentals', 'brand': 'Shree Ganesh Residency'},
    },
    '/settings/razorpay': {'connected': false, 'webhookPath': '/api/v1/webhooks/razorpay/org1'},
    '/rent-agreements/profile': {
      'owner': _person,
      'witness': _person,
      'propertyDocs': {
        'prop1': {'proofType': 'SALE_DEED', 'ownershipKey': 'o', 'electricityKey': 'e'},
      },
    },
    '/rent-agreements/prefill': {
      'flat': 'B Wing-301 · Shree Ganesh Residency',
      'propertyId': 'prop1',
      'propertyAddress': 'Baner Road, Baner, Pune 411045',
      'areaSqft': 1125.5,
      'tenant': {'name': _people[0], 'phone': '+919822010001', 'email': null},
      'lease': _terms,
      'profile': ready ? {'owner': _person, 'witness': _person} : null,
      'propertyDocs': ready ? {'proofType': 'SALE_DEED'} : null,
      'open': null,
    },
  } as Rec)[path] ?? null;
}
