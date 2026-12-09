import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import '../ops_session.dart';
import 'common.dart';

/// P1-OPS-07: find an account by mobile (any) or name / email (owners, staff); disable, enable or remove a resident.
class UsersScreen extends StatefulWidget {
  const UsersScreen({super.key, required this.session});

  final OpsSession session;

  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  final _q = TextEditingController();
  String? _query;
  Key _key = UniqueKey();

  void _search() {
    final q = _q.text.trim();
    if (q.length < 3) return;
    setState(() {
      _query = q;
      _key = UniqueKey();
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return OpsShell(
      session: widget.session,
      title: t.navUsers,
      subtitle: t.usersSubtitle,
      child: ListView(padding: pagePadding, children: [
        Row(children: [
          SizedBox(
            width: 380,
            child: TextField(
              key: const ValueKey('userSearch'),
              controller: _q,
              decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: t.searchUsers),
              onSubmitted: (_) => _search(),
            ),
          ),
          const SizedBox(width: 12),
          FilledButton(onPressed: _search, child: Text(t.search)),
        ]),
        const SizedBox(height: 16),
        if (_query != null)
          Loaded<List<dynamic>>(
            key: _key,
            load: () => widget.session.api.getList(Uri(path: '/ops/users', queryParameters: {'q': _query}).toString()),
            builder: (context, users, reload) => users.isEmpty
                ? EmptyState(icon: Icons.person_search, message: t.noUsers)
                : Column(children: [for (final u in users) UserCard(u: u as Rec, session: widget.session, onChanged: reload)]),
          ),
      ]),
    );
  }
}

class UserCard extends StatelessWidget {
  const UserCard({super.key, required this.u, required this.session, required this.onChanged});

  final Rec u;
  final OpsSession session;
  final VoidCallback onChanged;

  Future<void> _act(BuildContext context, String action) async {
    final t = AppLocalizations.of(context);
    final who = u['phone'] as String? ?? u['email'] as String? ?? '';
    final (title, body, label) = switch (action) {
      'disable' => (t.disableLogin, t.disableBody(who), t.disableLogin),
      'enable' => (t.enableLogin, t.enableBody(who), t.enableLogin),
      _ => (t.removeAccount, t.removeBody(who), t.removeAccount),
    };
    final reason = await askReason(context, title: title, body: body, action: label, danger: action != 'enable');
    if (reason == null || !context.mounted) return;
    if (await runWrite(context, () => session.api.post('/ops/users/${u['id']}/$action', {'reason': reason}))) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.done)));
      onChanged();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final role = u['role'] as String;
    final removed = u['removed'] == true;
    final resident = role == 'RESIDENT';
    final name = resident ? t.resident : (u['name'] as String? ?? '');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.all(16),
        child: Wrap(spacing: 16, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SizedBox(
            width: 360,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$name · ${roleLabel(t, role)}', style: const TextStyle(fontWeight: FontWeight.w600)),
              SelectableText([u['phone'], u['email']].whereType<String>().join(' · ')),
              if (u['orgName'] != null)
                InkWell(
                  onTap: () => context.go('/organizations/${u['orgId']}'),
                  child: Text(u['orgName'] as String, style: const TextStyle(color: AppColors.primary)),
                ),
              Text(t.userDates(fmtDate(u['createdAt']), u['lastSignIn'] == null ? '—' : fmtDateTime(u['lastSignIn'])),
                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
            ]),
          ),
          StatusChip(removed ? t.removed : (u['active'] == true ? t.active : t.disabled),
              removed || u['active'] != true ? ChipTone.danger : ChipTone.success),
          if (!removed && role != 'SUPER_ADMIN') ...[
            if (u['active'] == true)
              OutlinedButton(key: ValueKey('disable-${u['id']}'), onPressed: () => _act(context, 'disable'), child: Text(t.disableLogin))
            else
              OutlinedButton(key: ValueKey('enable-${u['id']}'), onPressed: () => _act(context, 'enable'), child: Text(t.enableLogin)),
            if (resident)
              TextButton(
                key: ValueKey('remove-${u['id']}'),
                style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                onPressed: () => _act(context, 'remove'),
                child: Text(t.removeAccount),
              ),
          ],
        ]),
      ),
    );
  }
}

String roleLabel(AppLocalizations t, String role) => switch (role) {
      'OWNER_ADMIN' => t.owner,
      'SUB_ADMIN' => t.staff,
      'RESIDENT' => t.resident,
      'GUARD' => t.guard,
      _ => t.operator,
    };
