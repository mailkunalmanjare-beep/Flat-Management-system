// Port of mobile_app/test/sample_server.dart: a made-up tenant. Nothing here reaches the live project.
import { addDays, isoDate, today } from '../core/format';
import type { Rec } from '../core/money';

const range = (a: number, b: number) => Array.from({ length: b - a }, (_, i) => a + i);
const _ago = (days: number) => new Date(Date.now() - days * 864e5).toISOString(), _day = (days: number) => addDays(today(), days);
const _month = (back: number) => { const n = new Date(); return isoDate(new Date(n.getFullYear(), n.getMonth() - back, 1)).slice(0, 7); };
export const USER = '00000000-0000-4000-8000-000000000001';
const _user = USER, _flat = '00000000-0000-4000-8000-000000000305';

const _items = [
  {'charge_type': 'RENT', 'description': 'Rent', 'qty': 1, 'rate': 125000, 'amount': 125000},
  {'charge_type': 'MAINTENANCE', 'description': 'Society maintenance and common area electricity', 'qty': 1, 'rate': 3500, 'amount': 3500},
  {'charge_type': 'WATER', 'description': 'Water', 'qty': 12, 'rate': 45.5, 'amount': 546},
];

const _bill = (back: number, status: string, paid: number): Rec => ({
      'id': `bill${back}`,
      'invoice_no': `INV/2026/00${40 - back}`,
      'kind': 'MONTHLY',
      'period': _month(back),
      'total': 129046,
      'discount': 0,
      'amount_paid': paid,
      'due_date': `${_month(back)}-05`,
      'grace_days': 5,
      'status': status,
      'invoice_items': _items,
      'payments': _payments.filter((p) => p.invoice_id === `bill${back}`),
    });

const _payments: Rec[] = [
  ...range(2, 7).map((k) => (
    {
      'id': `pay${k}`,
      'invoice_id': `bill${k}`,
      'type': 'INVOICE',
      'amount': 129046,
      'mode': k % 2 === 0 ? 'UPI' : 'BANK_TRANSFER',
      'source': 'MANUAL',
      'reference': `4123456789${k}${k}1`,
      'gateway_payment_id': null,
      'paid_at': `${_month(k)}-04T10:15:00Z`,
      'receipt_no': `RCT/2026/00${30 - k}`,
      'reverses_payment_id': null,
      'invoices': {'invoice_no': `INV/2026/00${40 - k}`, 'period': _month(k), 'kind': 'MONTHLY', 'total': 129046, 'invoice_items': _items, 'payments': []},
      'occupants': {'name': 'Priyanka Raghunathan Deshmukh'},
      'flats': {'number': '305', 'blocks': {'name': 'B Wing'}, 'properties': {'name': 'Shree Ganesh Residency'}},
    })),
];

const _bills = [_bill(0, 'PARTIAL', 29046), _bill(1, 'OVERDUE', 0), ...range(2, 7).map((k) => _bill(k, 'PAID', 129046))];

export const tenantTables: Record<string, Rec[]> = {
  'user_flats': [
    {'flat_id': _flat, 'relation': 'PRIMARY', 'occupant_id': 'occ1', 'flats': {'number': '305', 'properties': {'name': 'Shree Ganesh Residency'}, 'blocks': {'name': 'B Wing'}}},
    {'flat_id': 'flat2', 'relation': 'FAMILY', 'occupant_id': 'occ2', 'flats': {'number': '1204', 'properties': {'name': 'Lake View Towers Phase 2'}, 'blocks': null}},
  ],
  'invoices': _bills,
  'payments': _payments,
  'v_advance': [],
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
    {'id': 'n1', 'title': 'Water supply will be closed on Sunday for tank cleaning', 'body': 'The overhead tanks of all wings are cleaned on Sunday from 10 am to 4 pm. Please store enough water.', 'published_at': _ago(0), 'notice_reads': []},
    {'id': 'n2', 'title': 'Society meeting', 'body': 'Annual general meeting in the club house.', 'published_at': _ago(9), 'notice_reads': [{'user_id': _user}]},
  ],
  'complaints': [
    {'id': 'c1', 'title': 'Kitchen sink is leaking and the cabinet below is wet', 'category': 'PLUMBING', 'status': 'IN_PROGRESS', 'created_at': _ago(2), 'rating': null, 'description': 'Since yesterday evening. The plumber should bring a new trap.', 'preferred_visit': 'Weekdays after 6 pm', 'complaint_attachments': [{'file_key': 'a'}, {'file_key': 'b'}]},
    {'id': 'c2', 'title': 'Lift stops between floors', 'category': 'LIFT', 'status': 'RESOLVED', 'created_at': _ago(20), 'rating': null, 'description': null, 'preferred_visit': null, 'complaint_attachments': []},
  ],
  'complaint_comments': [
    {'id': 'm1', 'author_id': 'owner', 'body': 'The plumber comes tomorrow between 6 and 8 pm. Is someone at home?', 'status_change': 'IN_PROGRESS', 'file_keys': [], 'created_at': _ago(1)},
    {'id': 'm2', 'author_id': _user, 'body': 'Yes, thank you.', 'status_change': null, 'file_keys': [], 'created_at': _ago(1)},
  ],
  'org_settings': [
    {'upi_id': 'shreeganeshresidency@okhdfcbank', 'upi_qr_key': null, 'allow_partial_payments': true, 'razorpay_key_id': null},
  ],
  'payment_proofs': [],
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
  'room_photos': ['WALLS', 'FAN', 'TAPS'].map((place) => ({ 'id': `IN-${place}`, 'stage': 'IN', place, 'file_key': `room/${place}/IN`, 'created_at': _ago(190) })),
  'resident_invites': [
    {'id': 'f1', 'name': 'Raghunathan Deshmukh', 'family_relation': 'Father', 'phone': '+919822010002', 'accepted_at': null, 'revoked_at': null},
    {'id': 'f2', 'name': 'Asha', 'family_relation': null, 'phone': '+919822010003', 'accepted_at': _ago(3), 'revoked_at': null},
  ],
  'notifications': [
    {'id': 'x1', 'type': 'BILL', 'title': 'New bill ₹1,29,046', 'body': 'Due on 05 Dec. Pay before the grace days end.', 'data': {'invoice_id': 'bill0'}, 'read_at': null, 'created_at': _ago(1)},
    {'id': 'x2', 'type': 'COMPLAINT', 'title': 'Your complaint is in progress', 'body': null, 'data': {'complaint_id': 'c1'}, 'read_at': _ago(1), 'created_at': _ago(2)},
  ],
};

const _address = {'houseNo': '305, B Wing', 'street': 'Baner Road', 'colony': 'Baner', 'city': 'Pune', 'tehsil': 'Haveli', 'district': 'Pune', 'state': 'Maharashtra', 'policeStation': 'Chatushrungi', 'pincode': '411045'};

export const tenantApi = (): Rec => ({
    '/me': {
        'onboarded': true,
        'role': 'RESIDENT',
        'name': 'Priyanka Raghunathan Deshmukh',
        'email': 'priyanka.deshmukh@example.com',
        'phone': '+919822010001',
        'organization': {'name': 'Shree Ganesh Residency Rentals', 'brand': 'Shree Ganesh Residency'},
      },
    '/resident/owner': {'name': 'Ramesh Patil', 'phone': '+919822010009', 'organization': 'Shree Ganesh Residency Rentals'},
    '/resident/rent-agreement': {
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
    '/resident/police-verification': {
        'prefill': {'name': 'Priyanka Raghunathan Deshmukh', 'phone': '+919822010001', 'flat': '305', 'address': 'Baner Road', 'city': 'Pune', 'state': 'Maharashtra', 'pincode': '411045'},
        'application': {
          'status': 'REJECTED',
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
});
