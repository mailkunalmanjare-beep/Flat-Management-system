// Made-up data for the operator website.
import type { Rec } from '../core/money';

const address = { houseNo: '101', street: 'MG Road', colony: 'Hinjewadi', city: 'Pune', tehsil: 'Haveli', state: 'Maharashtra', district: 'Pune', policeStation: 'Hinjewadi', pincode: '411057' };
const person = { name: 'Ravi Kumar', mobile: '+919800000001', email: 'ravi@example.com', address: 'Pune', aadhaarLast4: '1234', aadhaarKey: 'agreements/o/a.pdf' };
const org = { id: 'o1', name: 'Sunrise Rentals and Property Management', planCode: 'PRO', planValidTill: '2027-03-31', status: 'ACTIVE', ownerEmail: 'owner@example.com', ownerPhone: '+919800000000', flats: 42, lastActivity: '2026-12-18T10:30:00Z' };
const request = { orgName: 'Sunrise Rentals', flat: 'Sunrise · 101', propertyAddress: 'MG Road, Pune', owners: [{ name: 'Owner', phone: '+919800000000', email: 'owner@example.com' }] };
const answers: Rec = {
  '/me': { onboarded: true, role: 'SUPER_ADMIN', name: 'Operator', email: 'operator@example.com' },
  '/ops/police-verifications/waiting': { count: 1 }, '/ops/rent-agreements/waiting': { count: 2 },
  '/ops/dashboard': {
    organizations: 6, suspended: 1, byPlan: { FREE: 2, PRO: 4 }, flats: 142, tenants: 120, residentLogins: 84, collectedThisMonth: 1825000, failedJobs: 1, expiringSoon: [{ id: 'o1', name: org.name, planCode: 'PRO', planValidTill: '2026-12-24' }],
    newOrganizations: ['2026-07', '2026-08', '2026-09', '2026-10', '2026-11', '2026-12'].map((month, i) => ({ month, count: [1, 0, 2, 1, 0, 2][i] })),
  },
  '/ops/organizations': [org, { ...org, id: 'o2', name: 'Green Park', planCode: 'FREE', planValidTill: null, status: 'SUSPENDED', flats: 4, lastActivity: null }],
  '/ops/organizations/o1': { ...org, statusReason: null, createdAt: '2026-01-10T10:00:00Z', properties: 3, tenants: 38, residentLogins: 20, messagesThisMonth: 210, monthlyMessages: 1000, maxFlats: 100, admins: [{ id: 'u0', name: 'Asha Patil', role: 'OWNER_ADMIN', email: 'owner@example.com', phone: '+919800000000', active: true }, { id: 'u2', name: 'Vikram', role: 'SUB_ADMIN', email: 'staff@example.com', phone: null, active: false }] },
  '/ops/organizations/o1/activity': [{ at: '2026-12-18T10:30:00Z', who: 'Asha Patil', entity: 'flat_charges', action: 'UPDATE', op: null }, { at: '2026-12-10T08:00:00Z', who: 'Operator', entity: 'organizations', action: 'UPDATE', op: 'PLAN' }],
  '/ops/plans': [{ code: 'FREE', name: 'Free', pricePerFlat: 0, maxFlats: 5, monthlyMessages: 50, features: [] }, { code: 'PRO', name: 'Professional', pricePerFlat: 25, maxFlats: 100, monthlyMessages: 1000, features: ['REMINDERS', 'REPORTS', 'EXPORTS'] }],
  '/ops/owner-invites': [
    { id: 'i1', name: 'Kunal', email: 'kunal@example.com', phone: '+919876543210', planCode: 'PRO', validTill: '2027-03-31', createdAt: '2026-12-15T10:00:00Z', emailSentAt: '2026-12-15T10:00:05Z', status: 'PENDING' }, { id: 'i2', name: 'Asha Patil', email: 'owner@example.com', phone: null, planCode: 'FREE', createdAt: '2026-01-09T10:00:00Z', status: 'ACCEPTED', orgId: 'o1', orgName: org.name },
  ],
  '/ops/users': [{ id: 'u1', role: 'RESIDENT', phone: '+919347221212', orgName: 'Sunrise Rentals', orgId: 'o1', active: true, removed: false, createdAt: '2026-12-08T10:00:00Z', lastSignIn: null }],
  '/ops/announcements': [{ id: 'n1', message: 'The app will be slow on Sunday from 1 to 2 in the night.', planCode: null, startsAt: '2026-12-01T00:00:00Z', endsAt: '2030-12-31T18:29:00Z' }],
  '/ops/jobs': [{ id: 7, queue: 'messages', enqueuedAt: '2026-12-18T10:30:00Z', message: { type: 'SMS', error: 'The phone that sends the messages is not online. Open the SMS app on it and try again.' } }],
  '/ops/police-verifications': [{ id: 'p1', orgName: 'Sunrise Rentals', flat: 'Sunrise · 101', residentName: 'Asha Patil', phone: '+919876543210', status: 'SUBMITTED', submittedAt: '2026-12-09T10:00:00Z' }],
  '/ops/police-verifications/p1': {
    ...request, residentName: 'Asha Patil', residentPhone: '+919876543210',
    application: {
      id: 'p1', status: 'SUBMITTED', photoKey: 'police/o/p.jpg', idDocKey: 'police/o/i.pdf', submittedAt: '2026-12-09T10:00:00Z',
      details: { personal: { firstName: 'Asha', relativeName: 'Ramesh Patil', relationType: 'D_O', mobile: '+919876543210', purpose: 'RESIDENTIAL', occupation: 'Service', gender: 'F', dateOfBirth: '1995-04-01' }, present: address, permanent: address, family: [{ relationship: 'Mother', firstName: 'Sunita', lastName: 'Patil', dateOfBirth: '1970-01-01' }], idType: 'AADHAAR', idLast4: '1234' },
    },
  },
  '/ops/rent-agreements': [{ id: 'a1', orgName: 'Sunrise Rentals', flat: 'Sunrise · 101', ownerName: 'Ravi Kumar', tenantName: 'Asha Patil', status: 'IN_PROCESS', submittedAt: '2026-12-12T10:00:00Z' }],
  '/ops/rent-agreements/a1': {
    ...request, areaSqft: 850.5, tenantName: 'Asha Patil', tenantPhone: '+919876543210',
    agreement: {
      id: 'a1', status: 'IN_PROCESS', submittedAt: '2026-12-12T10:00:00Z', tenantPart: { tenant: person, witness: person },
      ownerPart: { terms: { startDate: '2026-12-01', endDate: '2027-10-31', months: 11, rent: 15000, deposit: 50000, purpose: 'RESIDENTIAL', maintenance: 'INCLUDED' }, owner: person, witness: person, property: { proofType: 'INDEX_II', ownershipKey: 'agreements/o/i.pdf', electricityKey: 'agreements/o/e.pdf' } },
    },
  },
};
export const opsApi = (path: string, _q: Rec): Rec | null => answers[path] ?? null;
