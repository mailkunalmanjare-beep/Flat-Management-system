// P1-OCC-10: Add tenant asks Family or Bachelors; bachelors are entered one by one and one of them pays.
import React from 'react';
import { demo, resetDemo } from '../src/demo/server';
import { ApiFailure } from '../src/core/api';
import { api } from '../src/core/session';
import { pickPhoto } from '../src/device';
import { DeviceError, words } from '../src/device/types';
import t from '../src/l10n/owner';
import { OwnerApp } from '../src/owner/app';
import { tenantForm } from '../src/owner/occupant_dialogs';
import { mobileDigits } from '../src/ui/form';
import { newNav, screen, settle, show, signedIn, size, tap, tapText, type } from './kit';

const has = (x: string | RegExp) => screen.queryAllByText(x).length > 0;
const sent = () => demo.sent.map((x) => x.path).filter((p) => p !== '/files/upload-url');
const saved = () => demo.sent.find((x) => x.path === '/occupants/onboard')?.body as any;
const start = async (width: number) => {
  size(width); demo.answers['/occupants/onboard'] = { id: 'x', occupantId: 'new1' };
  await show(<></>);
  void tenantForm({ flats: [{ id: 'f1', number: '101', status: 'VACANT', properties: { name: 'Home' }, blocks: null }], occupantsOf: async () => [], flatId: 'f1' });
  await settle();
};
const person = async (name: string, phone: string, papers: string[] = []) => {
  await tap('addPerson'); await type('personName', name); await type('personPhone', phone);
  for (const p of papers) await tap('file-' + p);
  await tap('savePerson');
};
beforeEach(() => { resetDemo('owner'); (pickPhoto as jest.Mock).mockResolvedValue({ name: 'photo.jpg', bytes: new Uint8Array([1, 2]) }); });

test('phone, family: main person with papers, then the family with relations', async () => {
  await start(360);
  expect([has(t.whoLives), has(t.family), has(t.bachelors)]).toEqual([true, true, true]);
  await tap('house-FAMILY');
  expect(has(t.whoTenant)).toBe(true);
  await type('name', 'Asha Patil'); await type('phone', '9876543210');
  await tap('file-AADHAAR'); await tap('next');
  expect([has(t.whoFamily), has(t.mainPerson), has('Asha Patil')]).toEqual([true, true, true]);
  await tap('addPerson'); await type('personName', 'Rohan Patil'); await tap('savePerson');
  expect(has(t.chooseRelation)).toBe(true); // the relation is asked, the mobile number is not needed
  await tap('relation'); await tapText(t.relation('SON'));
  await tap('file-AADHAAR'); await tap('file-OTHER'); await tap('savePerson');
  expect([has('Rohan Patil'), has(t.relation('SON'))]).toEqual([true, true]);
  await tap('addPerson'); await type('personName', 'Sita'); await type('personPhone', '9876543210'); await tap('relation'); await tapText(t.relation('MOTHER')); await tap('savePerson');
  expect(has(t.sameMobile)).toBe(true); // the main person's number
  await type('personPhone', ''); await tap('savePerson');
  await tap('file-FAMILY_PHOTO'); await tap('next');
  await type('rent', '15000'); await tap('next'); expect(has('Rohan Patil, Sita')).toBe(true); await tap('done');
  expect(saved()).toMatchObject({ name: 'Asha Patil', household: 'FAMILY', documents: [{ docType: 'AADHAAR', fileKey: expect.any(String), fileName: 'photo.jpg' }, { docType: 'FAMILY_PHOTO', fileKey: expect.any(String), fileName: 'photo.jpg' }] });
  expect(saved().people.map((p: any) => [p.name, p.phone, p.relation, p.documents.map((d: any) => d.docType)])).toEqual([['Rohan Patil', '', 'SON', ['AADHAAR', 'OTHER']], ['Sita', '', 'MOTHER', []]]);
});
test('phone, bachelors: everyone with their papers, then who pays', async () => {
  await start(360);
  await tap('house-BACHELORS');
  await tap('next'); expect(has(t.addPeopleFirst)).toBe(true);
  await person('Ravi Kumar', '9812300001', ['AADHAAR']);
  await person('Amit Shah', '9812300002', ['AADHAAR', 'PAN', 'PHOTO']);
  await person('Sunil More', '9812300003');
  expect([has('Ravi Kumar'), has('Amit Shah'), has('Sunil More')]).toEqual([true, true, true]);
  await tap('next');
  expect(has(t.whoPays)).toBe(true);
  await tap('next'); expect(has(t.choosePayer)).toBe(true); // nobody is chosen for the owner
  await tap('payer-1'); await tap('next');
  await type('rent', '15000'); await tap('next');
  expect([has(t.allRight), has('Amit Shah'), has('Ravi Kumar, Sunil More')]).toEqual([true, true, true]);
  await tap('done');
  expect(sent()).toEqual(['/invites/check', '/occupants/onboard', '/occupants/new1/invite']);
  const b = saved();
  expect([b.name, b.phone, b.household, b.documents.map((d: any) => d.docType)]).toEqual(['Amit Shah', '+919812300002', 'BACHELORS', ['AADHAAR', 'PAN', 'PHOTO']]);
  expect(b.people.map((p: any) => [p.name, p.phone, p.documents.length])).toEqual([['Ravi Kumar', '+919812300001', 1], ['Sunil More', '+919812300003', 0]]);
});
test('a person can be corrected or removed; the same mobile twice is refused', async () => {
  await start(360);
  await tap('house-BACHELORS');
  await person('Ravi', '9812300001');
  await tap('addPerson'); await type('personName', 'Amit'); await type('personPhone', '9812300001'); await tap('savePerson');
  expect(has(t.sameMobile)).toBe(true);
  await type('personPhone', '9812300002'); await tap('savePerson');
  await tap('person-0'); await type('personName', 'Ravi Kumar'); await tap('savePerson');
  expect(has('Ravi Kumar')).toBe(true);
  await tap('person-0'); await tap('removePerson');
  expect([has('Ravi Kumar'), has('Amit')]).toEqual([false, true]);
});
test('computer: family is chosen at first; bachelors replace the name by the list', async () => {
  await start(1280);
  expect(screen.queryByTestId('name')).not.toBeNull();
  await tap('house-BACHELORS');
  expect(screen.queryByTestId('name')).toBeNull();
  await type('rent', '9000');
  await tapText(t.save); expect(has(t.addPeopleFirst)).toBe(true); expect(saved()).toBeUndefined();
  await person('Ravi', '9812300001'); await person('Amit', '9812300002');
  await tapText(t.save); expect(has(t.choosePayer)).toBe(true); expect(saved()).toBeUndefined();
  await tap('payer-0'); await tapText(t.save);
  expect(saved()).toMatchObject({ name: 'Ravi', household: 'BACHELORS', people: [{ name: 'Amit', phone: '+919812300002' }] });
});
test('the flat shows who pays and the family photo', async () => {
  const l = demo.owner.leases.find((x) => x.flat_id === 'flat31' && x.status === 'ACTIVE')!, who = demo.owner.occupants.find((o) => o.id === l.occupant_id)!;
  l.household = 'BACHELORS';
  demo.owner.occupants.push({ ...who, id: 'mate', name: 'Amit Shah', leases: [] });
  demo.owner.occupant_documents.push({ id: 'fp', occupant_id: who.id, doc_type: 'FAMILY_PHOTO', file_key: 'documents/o/f.jpg', created_at: '2026-12-01', occupants: { flat_id: 'flat31', name: who.name } });
  size(1280); await show(<OwnerApp s={await signedIn()} nav={newNav('/flats/flat31')} />); await settle();
  await tapText('Lease');
  expect([has('Amit Shah'), screen.queryAllByText(t.paysRent).length, has(`${t.bachelors} · 2`)]).toEqual([true, 1, true]);
  expect(screen.queryAllByLabelText(t.enumLabel('FAMILY_PHOTO'))).toHaveLength(1);
});
test('a photo shows at once; when sending fails, Save tries again and nothing is lost', async () => {
  const put = jest.spyOn(api, 'putToStorage').mockRejectedValue(new ApiFailure('NETWORK', 'Could not reach the server.'));
  await start(360);
  await tap('house-FAMILY'); await type('name', 'Asha'); await type('phone', '9876543210'); await tap('file-AADHAAR');
  expect(has(t.photoAdded)).toBe(true);
  await tap('next'); await tap('next'); await type('rent', '9000'); await tap('next'); await tap('done');
  expect([has(/Could not reach/), saved()]).toEqual([true, undefined]);
  put.mockRestore();
  await tap('done');
  expect(saved().documents).toHaveLength(1);
});
test('a family member can be added, corrected and removed later on the page of the flat', async () => {
  const l = demo.owner.leases.find((x) => x.flat_id === 'flat31' && x.status === 'ACTIVE')!;
  l.household = 'FAMILY';
  size(360); await show(<OwnerApp s={await signedIn()} nav={newNav('/flats/flat31')} />); await settle();
  await tap('addMember'); await type('personName', 'Rohan'); await tap('relation'); await tapText(t.relation('SON')); await tap('file-PAN'); await tap('savePerson');
  expect(demo.sent.filter((x) => x.path.startsWith('/occupants')).map((x) => [x.path.replace(/member\d+/, 'ID'), (x.body as any).relation ?? (x.body as any).docType])).toEqual([['/occupants', 'SON'], ['/occupants/ID/documents', 'PAN']]);
  expect([has('Rohan'), has(t.relation('SON'))]).toEqual([true, true]);
  await tapText('Rohan'); await tap('relation'); await tapText(t.relation('BROTHER')); await tap('savePerson');
  expect(has(t.relation('BROTHER'))).toBe(true);
  await tapText('Rohan'); await tap('removePerson'); await tap('confirm');
  expect(has('Rohan')).toBe(false);
});
test('a mobile number takes 10 digits and no more', async () => {
  expect(['98765432101', '9198765432', '91987654321', '+91 98765 43210', '919876543210', '09876543210', '98a7-6', '९८७६५४३२१०', ''].map(mobileDigits)).toEqual(['9876543210', '9198765432', '9198765432', '9876543210', '9876543210', '9876543210', '9876', '9876543210', '']);
  await start(360); await tap('house-FAMILY'); await type('phone', '98765432109999');
  expect(screen.getByTestId('phone').props.value).toBe('9876543210');
});
test('a photo that cannot be opened says what to do', async () => {
  (pickPhoto as jest.Mock).mockRejectedValue(new DeviceError(words.badPhoto));
  await start(360); await tap('house-FAMILY'); await tap('file-PAN');
  expect([has(words.badPhoto), has(t.photoAdded)]).toEqual([true, false]);
});
