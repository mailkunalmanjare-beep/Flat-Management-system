// Ports of resident_app/test/* and mobile_app/test/tenant_screens_test.dart.
import React from 'react';
import { ApiFailure } from '../src/core/api';
import { isOffline } from '../src/core/errors';
import type { Nav } from '../src/core/nav';
import { demo } from '../src/demo/server';
import { pickFile } from '../src/device';
import { TenantApp } from '../src/tenant/app';
import { figures } from '../src/tenant/dash';
import { KycBanner } from '../src/tenant/home';
import { linkOf, noticeWhen } from '../src/tenant/notices';
import { amountError, UpiPay } from '../src/tenant/pay';
import { balanceBefore } from '../src/tenant/pay_screens';
import { policeBody, policeForm } from '../src/tenant/police';
import { DetailsSummary } from '../src/tenant/profile';
import { TenantSession } from '../src/tenant/session';
import { lang, parentOf } from '../src/tenant/ui';
import { openDialog } from '../src/ui/overlay';
import { act, alerts, newNav, screen, settle, show, signedIn, size, tap, tapText, type } from './kit';

const PATHS = ['/', '/bills', '/bills/bill0', '/payments', '/payments/pay2', '/pay', '/complaints', '/complaints/new', '/complaints/c1', '/complaints/c2', '/notices', '/notifications', '/more', '/more/profile', '/more/family', '/more/lease', '/more/documents', '/more/police', '/more/agreement'];
let nav: Nav, s: TenantSession;
async function open(path = '/', width = 360) {
  size(width);
  s = new TenantSession(await signedIn());
  nav = newNav(path);
  await show(<TenantApp s={s} nav={nav} />);
  await settle();
  expect(s.status).toBe('ready');
}
const go = async (path: string) => { await act(async () => nav.go(path)); await settle(); };
const sent = (path: string) => demo.sent.filter((x) => x.path === path);
beforeEach(() => lang.set('en', false));
afterEach(() => s?.dispose());

test('rent figures: overdue, last receipt without deposits, next rent day, this year', () => {
  const now = new Date(2026, 11, 8);
  const invoices = [{ due_date: '2026-11-05', total: '14400', amount_paid: '7200', status: 'OVERDUE', grace_days: 0 }, { due_date: '2026-12-05', total: '14400', amount_paid: '0', status: 'UNPAID', grace_days: 5 }];
  const f = figures({
    dues: invoices, invoices, lease: { monthly_rent: '14400', due_day: 5, deposits: [] },
    payments: [
      { id: 'a', type: 'INVOICE', amount: '14400', paid_at: '2026-10-04T10:00:00Z', receipt_no: 'RCP/1' }, { id: 'b', type: 'INVOICE', amount: '7200', paid_at: '2026-11-06T10:00:00Z', receipt_no: 'RCP/2' },
      { id: 'c', type: 'DEPOSIT', amount: '28800', paid_at: '2026-12-01T10:00:00Z', receipt_no: 'RCP/3' },
      { id: 'd', type: 'INVOICE', amount: '1000', paid_at: '2026-12-02T10:00:00Z' }, { id: 'r', type: 'REVERSAL', amount: '1000', paid_at: '2026-12-02T10:00:00Z', reverses_payment_id: 'd' },
    ],
  }, now);
  expect(f.totalDue).toBe(21600);
  expect(f.totals).toEqual({ paidThisYear: 21600, pending: 14400, overdue: 7200 });
  expect(f.lastReceipt!.receipt_no).toBe('RCP/2');
  expect(f.nextRentDate).toBe('2027-01-05');
});
test('part payments: at least ₹500 unless the whole balance', () => {
  expect(amountError(lang.t, '400', 1000, true)).toMatch('500');
  expect(amountError(lang.t, '400', 400, true)).toBeNull();
  for (const v of ['', '0', '-5', 'abc', '1001']) expect(amountError(lang.t, v, 1000, true)).toBeTruthy();
});
test('the balance before a payment leaves out later and cancelled payments', () => {
  const x = (id: string, amount: number, paid_at: string, more = {}) => ({ id, type: 'INVOICE', amount, paid_at, reverses_payment_id: null, ...more });
  const payments = [x('a', 100, '2026-01-01'), x('b', 200, '2026-01-02'), x('c', 300, '2026-01-03'), x('z', 50, '2025-12-31'), x('r', 50, '2026-01-01', { type: 'REVERSAL', reverses_payment_id: 'z' })];
  expect(balanceBefore({ id: 'b', paid_at: '2026-01-02', invoices: { total: 1000, payments } })).toBe(900);
  expect(balanceBefore({ id: 'b', invoices: null })).toBeNull();
});
test('where Back and notifications lead', () => {
  expect(['/', '/more', '/more/lease', '/pay', '/payments/x', '/complaints/c1'].map(parentOf)).toEqual([null, '/', '/more', '/bills', '/payments', '/complaints']);
  expect([{ type: 'AGREEMENT' }, { type: 'BILL', data: { invoice_id: '7' } }, { type: 'COMPLAINT', data: { complaint_id: '8' } }, { type: 'NOTICE', data: { notice_id: '9' } }, { type: 'OTHER' }].map(linkOf)).toEqual(['/more/agreement', '/bills/7', '/complaints/8', '/notices', null]);
  const now = new Date(2026, 11, 8, 12);
  expect(noticeWhen(lang.t, new Date(2026, 11, 7, 23).toISOString(), now)).toBe(lang.t.yesterday);
  expect(noticeWhen(lang.t, new Date(2026, 10, 28).toISOString(), now)).toBe('28 Nov');
});
test('lost connections are recognised', () => {
  expect(isOffline(new TypeError('Network request failed'))).toBe(true);
  expect(isOffline(new ApiFailure('NETWORK', ''))).toBe(true);
  expect(isOffline(new ApiFailure('PHONE_INVALID', ''))).toBe(false);
});

describe.each([[320, 'hi'], [360, 'en'], [1280, 'mr'], [1500, 'en']] as const)('at %i px in %s', (width, code) => {
  test('every screen opens', async () => {
    await open('/', width);
    await act(async () => lang.set(code, false));
    for (const path of PATHS) {
      await go(path);
      expect(nav.path).toBe(path);
      expect(screen.queryByText(lang.t.retry)).toBeNull();
      expect([screen.queryAllByTestId('spinner').length, alerts()]).toEqual([0, 0]);
      expect(screen.queryAllByText(/undefined|NaN|\[object/)).toEqual([]);
      if (width < 700) expect(screen.getAllByRole('tab').length).toBeGreaterThanOrEqual(5);
    }
  }, 60000);
});
test('Home shows what is due, the KYC stage and the latest notice', async () => {
  await open();
  expect(screen.getByText('₹2,29,046')).toBeTruthy(); // ₹1,00,000 left of one bill and ₹1,29,046 of the other
  expect(screen.getByText('The PAN photo is blurred, please upload it again.')).toBeTruthy();
  expect(screen.getByText(/Water supply will be closed/)).toBeTruthy();
});
test('ADR-036: the 4 KYC stages', async () => {
  for (const [status, text] of [['NOT_SUBMITTED', 'Complete your KYC'], ['SUBMITTED', 'KYC under review'], ['APPROVED', 'KYC verified ✓']]) {
    const r = await show(<KycBanner status={status} onPress={() => {}} />);
    expect(screen.getByText(text)).toBeTruthy();
    await r.unmount();
  }
  await show(<KycBanner status="REJECTED" reason="PAN blurry" onPress={() => {}} />);
  for (const x of ['KYC rejected', 'PAN blurry', 'Fix now']) expect(screen.getByText(x)).toBeTruthy();
});
test('back: an opened page closes, a page goes to its tab, a tab goes Home, Home leaves the app', async () => {
  await open('/more');
  await tapText('My lease');
  expect(nav.path).toBe('/more/lease');
  expect(screen.getByText('Lease period')).toBeTruthy();
  await act(async () => void nav.back());
  expect(nav.path).toBe('/more');
  await go('/more/documents'); // from a link: nothing underneath
  await act(async () => void nav.back());
  expect(nav.path).toBe('/more');
  await act(async () => void nav.back());
  expect(nav.path).toBe('/');
  expect(nav.back()).toBe(false);
});
test('no internet: the tabs stay, a plain message and Retry', async () => {
  await open();
  demo.fail = true;
  await act(async () => nav.go('/complaints/c1'));
  for (let i = 0; i < 150 && !screen.queryByText('Retry'); i++) await act(async () => { await new Promise((r) => setTimeout(r, 100)); }); // the database library tries again by itself first
  expect(screen.getByText('Retry')).toBeTruthy();
  expect(screen.getAllByRole('tab')).toHaveLength(5);
  demo.fail = false;
  await tapText('Retry');
  expect(screen.getByText(/Kitchen sink/)).toBeTruthy();
}, 30000);
test('from one complaint to another shows the other one; a message is sent', async () => {
  await open('/complaints/c1');
  await go('/complaints/c2');
  expect(screen.getByText('Lift stops between floors')).toBeTruthy();
  await go('/complaints/c1');
  await type('message', ' Thank you ');
  await tap('send');
  expect(sent('/resident/complaints/c1/comments')[0].body).toEqual({ body: 'Thank you' });
});
test('a complaint needs a title and is sent with its photos', async () => {
  await open('/complaints/new');
  demo.answers['POST /resident/complaints'] = { id: 'c1' };
  await tap('submitComplaint');
  expect(sent('/resident/complaints')).toEqual([]);
  await type('title', 'Tap leaks');
  await tap('addPhoto');
  await tap('submitComplaint');
  expect(sent('/resident/complaints')[0].body).toEqual({ flatId: s.flatId, category: 'PLUMBING', title: 'Tap leaks', description: '', preferredVisit: null, photoKeys: [expect.stringContaining('sample/')] });
  expect(nav.path).toBe('/complaints/c1');
});
test('a complaint can be spoken: the words go into the box and a voice note goes with the photos', async () => {
  await open('/complaints/new');
  demo.answers['POST /resident/complaints'] = { id: 'c1' };
  await type('title', 'Tap');
  await type('description', 'Hello.');
  await tap('speak'); await tap('speak');
  await tap('voiceNote'); await tap('voiceNote');
  expect(screen.getByTestId('voiceNoteRemove')).toBeTruthy();
  await tap('submitComplaint');
  const upload = demo.sent.find((x) => x.path === '/files/upload-url' && x.body.contentType === 'audio/webm');
  expect(upload?.body).toEqual({ kind: 'complaints', contentType: 'audio/webm', size: 2 });
  const b = sent('/resident/complaints')[0].body;
  expect([b.description, b.photoKeys]).toEqual(['Hello. The bathroom tap is leaking since morning.', [expect.stringMatching(/\.webm$/)]]);
});
test('a family member is added; the sign-in details can be shared', async () => {
  await open('/more/family');
  demo.answers['POST /resident/family'] = { appUrl: 'https://x.test' };
  await tap('addFamily');
  await type('name', ' Asha  Rao ');
  await type('phone', '12345');
  await tap('save');
  expect(sent('/resident/family')).toEqual([]);
  await type('phone', '98765 43210');
  await tap('save');
  expect(sent('/resident/family')[0].body).toEqual({ flatId: s.flatId, name: 'Asha Rao', relation: '', phone: '+919876543210' });
  expect(screen.getByText('WhatsApp')).toBeTruthy();
});
test('signs in with name and mobile only; the name keeps its capitals; errors are shown', async () => {
  size(1280);
  const app = await signedIn();
  app.status = 'signedOut';
  app.me = null;
  s = new TenantSession(app);
  s.accessEnded = true;
  await show(<TenantApp s={s} nav={newNav('/login')} />);
  await settle();
  expect(screen.getByText(/Your access to the flat has ended/)).toBeTruthy();
  expect(screen.queryByText(/Google/)).toBeNull();
  demo.answers['POST /resident/login'] = new Response(JSON.stringify({ code: 'WRONG_LOGIN', message: 'Login ID or password is not right.' }), { status: 400 });
  await type('loginPhone', '98765 43210');
  await type('loginPassword', ' KMPT4827');
  await tap('loginButton');
  expect(sent('/resident/login')[0].body).toEqual({ phone: '+919876543210', password: 'KMPT4827' });
  expect(screen.getByText('Login ID or password is not right.')).toBeTruthy();
});
test('not a tenant: the right page', async () => {
  size(360);
  demo.answers['/me'] = { onboarded: true, role: 'OWNER_ADMIN' };
  s = new TenantSession(await signedIn());
  await show(<TenantApp s={s} nav={newNav()} />);
  await settle();
  expect(screen.getByText(lang.t.notResidentTitle)).toBeTruthy();
});
test('a tenant who lost the flat is signed out', async () => {
  demo.answers.user_flats = [];
  s = new TenantSession(await signedIn());
  await settle(20);
  expect(s.accessEnded).toBe(true);
  expect(s.status).toBe('signedOut');
});

describe('UPI payment (ADR-037, ADR-038)', () => {
  const upi = async () => { await open(); await act(async () => void openDialog((close) => <UpiPay s={s} close={close} invoiceId="inv1" title="December rent" balance={3870.97} upiId="owner@okaxis" />)); };
  test('needs a screenshot and a 12-digit UTR, then sends one bill', async () => {
    demo.answers['POST /resident/payment-proofs/read'] = { ok: false, status: 'UNKNOWN' };
    await upi();
    expect(screen.getByText('owner@okaxis')).toBeTruthy();
    expect(screen.getByText('₹3,870.97')).toBeTruthy();
    await type('utr', '12345');
    await tap('sendProof');
    expect(screen.getByText('Enter the 12-digit UTR')).toBeTruthy();
    await type('utr', '123456789012');
    await tap('sendProof');
    expect(sent('/resident/payment-proofs')).toEqual([]); // no screenshot yet
    await tap('uploadScreenshot');
    expect(screen.getByText(/Couldn't read the screenshot/)).toBeTruthy();
    await tap('sendProof');
    expect(sent('/resident/payment-proofs').map((x) => x.body)).toEqual([{ invoiceId: 'inv1', amount: 3870.97, utr: '123456789012', fileKey: expect.stringContaining('sample/') }]);
  });
  test('a read screenshot fills the UTR', async () => {
    demo.answers['POST /resident/payment-proofs/read'] = { ok: true, status: 'SUCCESS', utr: '412356789012', amount: 3870.97, paidAt: '2026-12-08T10:15', payeeUpi: 'owner@okaxis' };
    await upi();
    await tap('uploadScreenshot');
    expect(screen.getByText(/Read from screenshot/)).toBeTruthy();
    await tap('sendProof');
    expect(sent('/resident/payment-proofs')[0].body.utr).toBe('412356789012');
  });
  test('a waiting screenshot hides Pay now; a rejected one shows the reason', async () => {
    demo.answers.payment_proofs = [{ invoice_id: 'bill0', status: 'PENDING', amount: 1 }, { invoice_id: 'bill1', status: 'REJECTED', amount: 1, reject_reason: 'Amount not received' }];
    await open('/bills');
    expect(screen.getByText(/waiting for owner/)).toBeTruthy();
    expect(screen.getByText('Not accepted: Amount not received')).toBeTruthy();
    expect(screen.getAllByText('Pay now')).toHaveLength(1);
  });
  test('Pay opens the UPI dialog for the chosen bill', async () => {
    await open('/pay?invoice=bill1');
    await tap('payByUpi');
    expect(screen.getByText('shreeganeshresidency@okhdfcbank')).toBeTruthy();
  });
});

describe('KYC details', () => {
  const occ = { name: 'Rahul Sharma', phone: '+919876543210', permanent_address: '12 MG Road, Pune', date_of_birth: '2005-12-29', gender: 'M', members_count: 2, profile_submitted_at: 'x', kyc_status: 'NOT_SUBMITTED' };
  test('saved details show as a summary; Edit opens the form', async () => {
    const edit = jest.fn();
    await show(<DetailsSummary occ={occ} onEdit={edit} />);
    for (const x of ['Rahul Sharma', '12 MG Road, Pune', 'Details saved', '29 Dec 2005']) expect(screen.getByText(x)).toBeTruthy();
    await tap('editDetails');
    expect(edit).toHaveBeenCalled();
  });
  test('an Aadhaar photo fills the form and is kept; then the details are sent', async () => {
    demo.answers.occupants = [{ ...occ, profile_submitted_at: null, emergency_contact: null }];
    demo.answers['POST /kyc/aadhaar-qr'] = { name: 'Rahul K Sharma', address: 'Nagpur', dateOfBirth: '2000-01-02', gender: 'M', last4: '4321' };
    await open('/more/profile');
    await tap('autofill');
    expect(sent('/kyc/aadhaar-qr')[0].body).toEqual({ text: 'qr' });
    expect(sent('/resident/documents')[0].body).toMatchObject({ docType: 'AADHAAR', idLast4: '4321' });
    await type('ePhone', '123');
    await tap('saveDetails');
    expect(sent('/resident/profile')).toEqual([]);
    await type('ePhone', '9876500000');
    await tap('saveDetails');
    expect(sent('/resident/profile')[0].body).toEqual({ flatId: s.flatId, name: 'Rahul K Sharma', phone: '+919876543210', email: '', permanentAddress: 'Nagpur', occupation: '', membersCount: 2, emergencyName: '', emergencyPhone: '+919876500000', dateOfBirth: '2000-01-02', gender: 'M' });
  });
  test('a PAN asks for its last 4 characters first', async () => {
    (pickFile as jest.Mock).mockClear();
    await open('/more/profile');
    await tap('doc-PAN');
    await type('last4', '12');
    await tap('save');
    expect(pickFile).not.toHaveBeenCalled();
    await type('last4', '123f');
    await tap('save');
    expect(sent('/resident/documents')[0].body).toMatchObject({ docType: 'PAN', idLast4: '123F' });
  });
});

describe('police verification (ADR-043)', () => {
  const address = { city: 'Pune', state: 'Maharashtra', district: 'Pune', policeStation: 'Hinjewadi', pincode: '411057' };
  const details = {
    personal: { firstName: 'Asha', lastName: 'Patil', relativeName: 'Ramesh Patil', relationType: 'D_O', mobile: '+919876543210', purpose: 'RESIDENTIAL', occupation: 'Service', gender: 'F', dateOfBirth: '1995-04-01' },
    present: address, permanent: address, family: [{ firstName: 'Ravi', relationship: 'Brother', dateOfBirth: '2001-02-03' }], idType: 'AADHAAR', idLast4: '1234',
  };
  const previous = { status: 'REJECTED', details };
  test('a rejected application is sent again as it was; an empty address is left out', () => {
    const f = policeForm({ name: 'Asha Patil' }, previous), b = policeBody('f1', f.steps, f.members);
    expect(b.details.personal).toEqual({ ...details.personal, middleName: null });
    expect(b.details.previous).toBeNull();
    expect(b.details.permanent).toMatchObject(address);
    expect(b.details.family).toEqual([{ firstName: 'Ravi', lastName: null, relationship: 'Brother', dateOfBirth: '2001-02-03', mobile: null, idType: null, idLast4: null }]);
    expect(policeBody('f1', [f.steps[0], { ...f.steps[1], same: true, now_city: 'Nashik' }, f.steps[2], f.steps[3]], []).details.permanent.city).toBe('Nashik');
    expect(policeForm({ name: 'Priyanka R D Deshmukh', phone: '+919822010001' }).steps[0]).toMatchObject({ first: 'Priyanka', middle: 'R D', last: 'Deshmukh', mobile: '9822010001' });
  });
  test('nothing is sent without the files; then it goes to the server', async () => {
    demo.answers['/resident/police-verification'] = { prefill: {}, application: previous };
    await open('/more/police');
    await tap('resubmitPolice');
    for (const i of [0, 1, 2]) await tap('policeNext' + i);
    await tap('policeConfirm');
    await tap('policeNext3');
    expect(sent('/resident/police-verification')).toEqual([]);
    expect(screen.getAllByText("Upload the tenant's photo and the identity document scan.")).toHaveLength(2);
    await tap('upload-photoKey');
    await tap('upload-idDocKey');
    await tap('policeNext3');
    expect(sent('/resident/police-verification')[0].body).toMatchObject({ flatId: s.flatId, photoKey: expect.any(String), idDocKey: expect.any(String) });
  });
  test('the summary shows what was sent', async () => {
    demo.answers['/resident/police-verification'] = { prefill: {}, application: { ...previous, details: { ...details, idType: 'PAN', idLast4: '123F' } } };
    await open('/more/police');
    for (const x of ['Asha Patil', 'Daughter of Ramesh Patil', 'PAN card ·· 123F']) expect(screen.getByText(x)).toBeTruthy();
  });
});

describe('rent agreement (ADR-044)', () => {
  const witness = { name: 'Ravi', mobile: '+919800000001', address: 'Nagpur', aadhaarLast4: '4321', aadhaarKey: 'agreements/o/w.pdf' };
  const tenant = { name: 'Asha Patil', mobile: '+919876543210', dateOfBirth: '1995-04-01', address: 'Nagpur', aadhaarLast4: '1234', panLast4: '123F', aadhaarKey: 'agreements/o/a.pdf', panKey: 'agreements/o/p.pdf', photoKey: 'agreements/o/f.jpg', addressProofKey: 'agreements/o/d.pdf' };
  const view = (status: string, fixBy: string | null = null, tenantPart: any = null) => ({
    flat: 'Sunrise · 101', propertyAddress: 'MG Road, Pune', prefill: { name: 'Asha Patil', phone: '+919876543210', permanentAddress: 'Nagpur', dateOfBirth: '1995-04-01' },
    agreement: {
      id: 'a1', status, fixBy, rejectReason: fixBy && 'PAN is blurry', tenantPart, agreementKey: status === 'REGISTERED' ? 'agreements/o/r.pdf' : null,
      ownerPart: { terms: { startDate: '2026-12-01', endDate: '2027-10-31', months: 11, rent: 15000, deposit: 50000 }, owner: { name: 'Owner One', mobile: '+919800000000', aadhaarLast4: '9999' } },
    },
  });
  const at = async (...a: Parameters<typeof view>) => { demo.answers['/resident/rent-agreement'] = view(...a); await open('/more/agreement'); };
  test("waiting for the tenant: terms are shown, the owner's ID is not", async () => {
    await at('WAITING_TENANT');
    expect(screen.getByText('₹15,000')).toBeTruthy();
    expect(screen.getByText('Owner One')).toBeTruthy();
    expect(screen.queryByText('9999')).toBeNull();
    expect(screen.queryByText('Aadhaar card')).toBeNull();
    expect(screen.getByTestId('fillAgreement')).toBeTruthy();
    expect(s.agreementDue).toBe(true);
    for (const [code, text] of [['hi', 'मेरी जानकारी जोड़ें'], ['mr', 'माझी माहिती जोडा']] as const) { await act(async () => lang.set(code, false)); expect(screen.getByText(text)).toBeTruthy(); }
  });
  test.each([['REJECTED', 'OWNER', false, false], ['REJECTED', 'TENANT', true, false], ['REGISTERED', null, false, true]] as const)('%s, to fix by %s: edit %s, download %s', async (status, by, edit, download) => {
    await at(status, by, { tenant, witness });
    expect(!!screen.queryByTestId('fillAgreement')).toBe(edit);
    expect(!!screen.queryByTestId('downloadAgreement')).toBe(download);
  });
  test('nothing is sent without the documents', async () => {
    await at('WAITING_TENANT');
    await tap('fillAgreement');
    expect(screen.getByDisplayValue('Asha Patil')).toBeTruthy();
    expect(screen.getByDisplayValue('9876543210')).toBeTruthy();
    await tap('agreementConfirm');
    await tap('submitAgreement');
    expect(sent('/resident/rent-agreement/a1')).toEqual([]);
    expect(screen.getAllByText('Upload this document')).toHaveLength(5); // tenant: 4, witness: Aadhaar
  });
  test('a fixed part is sent again, after the declaration is ticked', async () => {
    await at('REJECTED', 'TENANT', { tenant, witness });
    await tap('fillAgreement');
    await tap('submitAgreement');
    expect(sent('/resident/rent-agreement/a1')).toEqual([]);
    await tap('agreementConfirm');
    await tap('submitAgreement');
    const b = sent('/resident/rent-agreement/a1')[0].body;
    expect(b.tenant).toEqual({ ...tenant, email: null, occupation: null });
    expect(b.witness).toEqual(witness);
    expect(screen.queryByTestId('submitAgreement')).toBeNull();
  });
});
test('a lease renewal is asked for with a date and a note', async () => {
  await open('/more/lease');
  await tap('renew');
  await tap('dateOk');
  await type('note', 'One more year');
  await tap('save');
  expect(sent('/resident/lease-requests')[0].body).toMatchObject({ flatId: s.flatId, type: 'RENEW', note: 'One more year', requestedDate: expect.stringMatching(/^\d{4}-\d\d-\d\d$/) });
});
test('deleting the account asks first', async () => {
  await open('/more');
  await tap('deleteAccount');
  expect(sent('/resident/delete-account')).toEqual([]);
  await tapText(lang.t.delete);
  expect(sent('/resident/delete-account')).toHaveLength(1);
});

test('advance rent: what is kept is on Home; one receipt in Payments, not one for each bill it paid', async () => {
  demo.answers.v_advance = [{ left_amount: 25000 }];
  demo.answers.payments = [
    { id: 'a', type: 'ADVANCE', mode: 'CASH', amount: 40123, receipt_no: 'R-ADV', paid_at: new Date().toISOString(), invoice_id: null, advance_id: null, reverses_payment_id: null, invoices: null },
    { id: 'u', type: 'INVOICE', mode: 'ADVANCE', amount: 15123, receipt_no: null, paid_at: new Date().toISOString(), invoice_id: 'bill1', advance_id: 'a', reverses_payment_id: null, invoices: null }];
  await open('/');
  expect([screen.queryAllByText('Advance rent').length > 0, screen.queryAllByText(/^₹25,000/).length > 0]).toEqual([true, true]);
  await go('/payments');
  expect([screen.queryAllByText(/₹40,123/).length > 0, screen.queryAllByText(/^Advance rent/).length > 0, screen.queryAllByText(/^-?₹15,123(\.00)?$/).length]).toEqual([true, true, 1]); // only in the total "Paid" of this year
  await go('/payments/a');
  expect(screen.queryAllByText('Advance rent').length > 0).toBe(true);
});
