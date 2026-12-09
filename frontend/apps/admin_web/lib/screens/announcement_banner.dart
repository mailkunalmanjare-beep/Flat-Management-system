import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import 'common.dart';

/// P1-OPS-08 (ADR-041): the operator's live announcements for this owner's plan (RLS), minus the ones they closed.
/// Loaded once per 5 minutes for all pages.
class AnnouncementBanner extends StatefulWidget {
  const AnnouncementBanner({super.key, required this.api});

  final ApiClient api;

  static DateTime _at = DateTime(2000);
  static Future<List<Rec>>? _future;
  static final _closed = <String>{};

  static Future<List<Rec>> _load() {
    if (_future == null || DateTime.now().difference(_at) > const Duration(minutes: 5)) {
      _at = DateTime.now();
      _future = () async {
        final r = await Future.wait<List<dynamic>>([
          db.from('announcements').select('id, message').order('starts_at'),
          db.from('announcement_dismissals').select('announcement_id'),
        ]);
        final dismissed = {for (final d in r[1]) d['announcement_id'] as String};
        return [for (final a in r[0].cast<Rec>()) if (!dismissed.contains(a['id'])) a];
      }()
        ..catchError((_) {
          _future = null; // a banner is never worth an error page
          return <Rec>[];
        });
    }
    return _future!;
  }

  @override
  State<AnnouncementBanner> createState() => _AnnouncementBannerState();
}

class _AnnouncementBannerState extends State<AnnouncementBanner> {
  @override
  Widget build(BuildContext context) => FutureBuilder<List<Rec>>(
        future: AnnouncementBanner._load(),
        builder: (context, s) {
          final list = (s.data ?? const <Rec>[]).where((a) => !AnnouncementBanner._closed.contains(a['id'])).toList();
          if (list.isEmpty) return const SizedBox.shrink();
          return Column(children: [for (final a in list) _banner(context, a)]);
        },
      );

  Widget _banner(BuildContext context, Rec a) => Container(
        key: ValueKey('announcement-${a['id']}'),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(16, 10, 6, 10),
        decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: BorderRadius.circular(AppShape.md)),
        child: Row(children: [
          const Icon(Icons.campaign_outlined, color: AppColors.primary),
          const SizedBox(width: 12),
          Expanded(child: Text(a['message'] as String)),
          IconButton(
            tooltip: AppLocalizations.of(context).close,
            icon: const Icon(Icons.close, size: 18),
            onPressed: () {
              setState(() => AnnouncementBanner._closed.add(a['id'] as String));
              widget.api.post('/announcements/${a['id']}/dismiss', const {}).ignore(); // closed here at once; the server remembers it
            },
          ),
        ]),
      );
}
