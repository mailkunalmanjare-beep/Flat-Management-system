// Port of resident_app/lib/screens/notices_screen.dart (P2-RNT-01, P2-RNT-03).
import React, { useState } from 'react';
import { Pressable, View } from 'react-native';
import { daysBetween, fmtDate, fmtDateTime, isoDate } from '../core/format';
import { Btn, Card, Chip, EmptyState, Initials, Row, T, Tile } from '../ui/base';
import { PillTabs } from '../ui/data';
import { Ic } from '../ui/icons';
import { Loaded, useLoad } from '../ui/loaded';
import { Dialog, openDialog } from '../ui/overlay';
import { Page, usePanel } from '../ui/shell';
import { C, R, usePhone } from '../ui/theme';
import { db, rows, type Rec } from './session';
import { Frame, LoadedPage, Narrow, storedLink, useOwner, useT, useTenant, type Texts } from './ui';
import { StoredVoice } from '../ui/voice';

const isUnread = (n: Rec) => !n.notice_reads.length;

/** All / Unread tabs and a grid of notice cards; unread ones have a blue border. Opening one marks it read. */
export function NoticesScreen() {
  const { s, t } = useTenant(), [tab, setTab] = useState(0), w = usePanel(), cols = w >= 1100 ? 3 : w >= 700 ? 2 : 1;
  const q = useLoad(() => rows(db.from('notices').select('id, title, body, voice_key, published_at, notice_reads(user_id)').order('published_at', { ascending: false }).limit(100)), 'notices', { keep: true });
  const read = async (n: Rec) => { await s.api.post(`/resident/notices/${n.id}/read`, {}); void s.refreshCounts(); };
  return (
    <LoadedPage of={q} title={t.navNotices}>
      {(all, reload) => {
        const unread = all.filter(isUnread), list = tab === 0 ? all : unread;
        const open = (n: Rec) => {
          if (isUnread(n)) read(n).then(reload).catch(() => {});
          void openDialog((close) => <Dialog width={520} title={n.title} close={() => close()} actions={[{ label: t.close, onPress: () => close() }]}><T s={12} c={C.textMuted}>{fmtDateTime(n.published_at)}</T>{!!n.body && <T sel style={{ marginTop: 12 }}>{n.body}</T>}{!!n.voice_key && <View style={{ marginTop: 12 }}><StoredVoice words={t.voice} link={() => storedLink(s, n.voice_key)} /></View>}</Dialog>);
        };
        return (
          <Frame title={t.navNotices} subtitle={t.unreadCount(unread.length)} wide
            actions={<><PillTabs labels={[t.tabAll, t.tabUnread]} selected={tab} onSelect={setTab} />{unread.length > 0 && <Btn kind="text" icon="check" label={t.markAllRead} style={{ backgroundColor: C.surfaceAlt }} onPress={async () => { await Promise.all(unread.map(read)); await reload(); }} />}</>}>
            {!list.length ? <EmptyState icon="campaign_outlined" message={t.noticesEmpty} /> : (
              <Page>{Array.from({ length: Math.ceil(list.length / cols) }, (_, r) => <View key={r} style={{ flexDirection: 'row', gap: 16, alignItems: 'stretch' }}>{Array.from({ length: cols }, (_, k) => { const n = list[r * cols + k]; return <View key={k} style={{ flex: 1, minWidth: 0 }}>{n && <NoticeCard n={n} onPress={() => open(n)} />}</View>; })}</View>)}</Page>
            )}
          </Frame>
        );
      }}
    </LoadedPage>
  );
}
/** "2 hours ago", "Yesterday", else "28 Nov". */
export function noticeWhen(t: Texts, iso: string, now = new Date()): string {
  const at = new Date(iso), days = daysBetween(isoDate(at), isoDate(now));
  if (days === 0) { const h = Math.floor((now.getTime() - at.getTime()) / 3600000); return h < 1 ? t.minutesAgo : t.hoursAgo(h); }
  return days === 1 ? t.yesterday : at.getFullYear() === now.getFullYear() ? fmtDate(at).slice(0, 6) : fmtDate(at);
}
function NoticeCard({ n, onPress }: { n: Rec; onPress: () => void }) {
  const t = useT(), phone = usePhone(), unread = isUnread(n), o = useOwner(), name = o?.name ?? o?.organization;
  return (
    <Pressable role="button" onPress={onPress} style={({ pressed }) => ({ flex: 1, padding: phone ? 16 : 22, borderRadius: R.card, borderWidth: 1, borderColor: unread ? C.primaryMuted : C.border, backgroundColor: pressed ? C.primarySoft : C.surface })}>
      <Row between gap={8}><Chip label={unread ? t.newBadge : t.read} t={unread ? 'primary' : 'neutral'} /><T s={12} c={C.textMuted}>{noticeWhen(t, n.published_at)}</T></Row>
      <T s={18} w={600} style={{ marginTop: 14 }}>{n.title}</T><T max={4} lh={1.5} style={{ marginTop: 10, marginBottom: 14 }}>{n.body}</T>
      <View style={{ flex: 1 }} />
      {name && <Row gap={8}><Initials name={name} size={26} t="neutral" /><View style={{ flex: 1 }}><T s={12} c={C.textMuted}>{t.noticeAuthor(name)}</T></View></Row>}
    </Pressable>
  );
}

const ICON: Record<string, string> = { BILL: 'receipt_long_outlined', PAYMENT: 'check_circle_outline', NOTICE: 'campaign_outlined', COMPLAINT: 'build_outlined', LEASE: 'description_outlined', DOCUMENT: 'folder_outlined', AGREEMENT: 'description_outlined' };
/** The page a notification opens. */
export function linkOf(n: Rec): string | null {
  const d = n.data ?? {};
  if (d.complaint_id) return '/complaints/' + d.complaint_id;
  if (d.invoice_id) return '/bills/' + d.invoice_id;
  if (d.notice_id) return '/notices';
  return ({ LEASE: '/more/lease', DOCUMENT: '/more/documents', AGREEMENT: '/more/agreement' } as Record<string, string>)[n.type] ?? null;
}
/** Notification centre; the bell's number is live (TenantSession). */
export function NotificationsScreen() {
  const { s, t, nav } = useTenant();
  const q = useLoad(() => rows(db.from('notifications').select().order('created_at', { ascending: false }).limit(100)), 'notifications', { tick: s.unread });
  return (
    <Frame title={t.notifications}>
      <Loaded of={q} retry={t.retry}>
        {(list) => !list.length ? <EmptyState icon="notifications_none" message={t.noNotifications} /> : (
          <Narrow gap={8}>
            <Row end><Btn kind="text" icon="done_all" label={t.markAllRead} onPress={async () => { await s.api.post('/notifications/read', {}); await s.refreshUnread(); }} /></Row>
            {list.map((n) => {
              const isNew = !n.read_at, link = linkOf(n);
              return (
                <Card key={n.id} pad={12} color={isNew ? C.primarySoft : undefined}>
                  <Tile lead={<Ic n={ICON[n.type] ?? 'notifications_outlined'} color={C.primary} size={22} />} title={<T w={isNew ? 600 : 400}>{n.title}</T>} sub={[n.body, fmtDateTime(n.created_at)].filter(Boolean).join('\n')}
                    onPress={async () => { if (isNew) { await s.api.post(`/notifications/read?id=${n.id}`, {}); await s.refreshUnread(); } if (link) nav.push(link); }} />
                </Card>
              );
            })}
          </Narrow>
        )}
      </Loaded>
    </Frame>
  );
}
