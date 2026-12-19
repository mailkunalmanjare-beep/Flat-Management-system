import React, { type ReactNode } from 'react';
import { View } from 'react-native';
import { inr } from '../core/format';
import { Chip, T } from '../ui/base';
import { C } from '../ui/theme';
import { db, rows, type Rec } from './session';
import { useT } from './ui';

/** ADR-037: each bill's (or the deposit's) latest UPI screenshot, by invoice_id or deposit_id. */
export async function loadProofs(occupant: string): Promise<Record<string, Rec>> {
  const out: Record<string, Rec> = {};
  for (const p of await rows(db.from('payment_proofs').select('invoice_id, deposit_id, amount, status, reject_reason, created_at').eq('occupant_id', occupant).order('created_at', { ascending: false }))) out[p.invoice_id ?? p.deposit_id] ??= p;
  return out;
}
export const proofWaiting = (p?: Rec | null) => p?.status === 'PENDING';
/** Instead of Pay now while the owner checks a screenshot; the owner's reason above Pay now after a rejection. */
export function ProofGate({ proof, children }: { proof?: Rec | null; children: ReactNode }) {
  const t = useT();
  if (proofWaiting(proof)) return <Chip label={t.waitingForOwner(inr(proof!.amount))} t="primary" />;
  if (proof?.status !== 'REJECTED') return <>{children}</>;
  return <View style={{ alignItems: 'flex-end', gap: 4 }}><T s={12} c={C.danger} right>{t.proofRejected(proof.reject_reason ?? '')}</T>{children}</View>;
}
