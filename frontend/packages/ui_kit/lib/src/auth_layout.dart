import 'package:flutter/material.dart';

import 'line_icon.dart';
import 'phone.dart';
import 'theme.dart';

/// Login / sign-up / onboarding layout from Login.dc.html: #F6F6F8 frame; ≥ 900 px a blue brand panel
/// (logo, 44 px headline, body, decorative collection card, ring) beside the white form panel; below that the
/// form panel only. [title]/[subtitle] head the form; [footer] sits under a hairline at the bottom.
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.productName,
    required this.tagline,
    required this.child,
    this.body,
    this.title,
    this.subtitle,
    this.footer,
    this.formWidth = 400,
  });

  final String productName;
  final String tagline; // the big headline on the blue panel
  final String? body;
  final String? title;
  final String? subtitle;
  final Widget? footer;
  final Widget child;
  final double formWidth;

  @override
  Widget build(BuildContext context) {
    final phone = isPhone(context);
    final form = Container(
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(26)),
      child: Center(
        child: SingleChildScrollView(
          padding: phone ? const EdgeInsets.symmetric(horizontal: 20, vertical: 24) : const EdgeInsets.all(40),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: formWidth),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (title != null) Text(title!, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w600, color: AppColors.text)),
              if (subtitle != null)
                Padding(padding: const EdgeInsets.only(top: 4), child: Text(subtitle!, style: const TextStyle(fontSize: 14, color: AppColors.textMuted))),
              if (title != null || subtitle != null) const SizedBox(height: 16),
              child,
              if (footer != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.only(top: 14),
                  decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.divider))),
                  child: DefaultTextStyle.merge(
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                    child: footer!,
                  ),
                ),
              ],
            ]),
          ),
        ),
      ),
    );

    // MOB-03: no frame on phones, the form gets the whole screen
    if (phone) return Scaffold(backgroundColor: AppColors.surface, body: SafeArea(child: form));
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: LayoutBuilder(builder: (context, c) {
          final wide = c.maxWidth >= 900;
          final pad = c.maxWidth < 600 ? 8.0 : 24.0;
          return Padding(
            padding: EdgeInsets.all(pad),
            child: Center(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 1400),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: AppColors.frame, borderRadius: BorderRadius.circular(AppShape.frame)),
                child: wide
                    ? Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Expanded(child: _BrandPanel(productName: productName, headline: tagline, body: body)),
                        const SizedBox(width: 16),
                        Expanded(child: form),
                      ])
                    : form,
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel({required this.productName, required this.headline, this.body});

  final String productName;
  final String headline;
  final String? body;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(26)),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          Positioned(
            right: -120,
            bottom: -140,
            child: Container(
              width: 460,
              height: 460,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFF4D8DF5), width: 60)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(40),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                  child: const LineIcon(DIcons.house, size: 24, color: AppColors.primary, stroke: 1.8),
                ),
                const SizedBox(width: 12),
                Text(productName, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: Colors.white)),
              ]),
              const Spacer(),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Text(headline,
                    style: const TextStyle(fontSize: 44, height: 1.15, fontWeight: FontWeight.w600, letterSpacing: -1, color: Colors.white)),
              ),
              if (body != null) ...[
                const SizedBox(height: 18),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Text(body!, style: const TextStyle(fontSize: 15, color: AppColors.primaryTint)),
                ),
              ],
              const SizedBox(height: 18),
              const ExcludeSemantics(child: _SampleCard()),
            ]),
          ),
        ]),
      );
}

/// Decorative "collected this month" card on the brand panel (illustration only, no real data).
class _SampleCard extends StatelessWidget {
  const _SampleCard();

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(maxWidth: 340),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppShape.lg),
          boxShadow: const [BoxShadow(color: Color(0x40141E32), blurRadius: 40, offset: Offset(0, 18))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(child: Text('Collected this month', style: TextStyle(fontSize: 12, color: AppColors.textMuted))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(color: AppColors.successSoft, borderRadius: BorderRadius.circular(999)),
              child: const Text('↑ 3.2%', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: AppColors.success)),
            ),
          ]),
          const SizedBox(height: 10),
          const Text('₹2,75,550',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w600, color: AppColors.text, fontFeatures: [FontFeature.tabularFigures()])),
          const SizedBox(height: 10),
          SizedBox(
            height: 44,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (final (i, h) in const [0.5, 0.65, 0.55, 0.8, 1.0].indexed) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    height: 44 * h,
                    decoration: BoxDecoration(color: i == 4 ? AppColors.primary : AppColors.primaryMuted, borderRadius: BorderRadius.circular(999)),
                  ),
                ),
              ],
            ]),
          ),
        ]),
      );
}

/// `.lbl` + field: the design puts a 12/500 label above each input instead of inside the border.
class LabeledField extends StatelessWidget {
  const LabeledField({super.key, required this.label, required this.child, this.trailing});

  final String label;
  final Widget child;
  final Widget? trailing; // e.g. "Forgot password?" on the label row

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.textLabel))),
          ?trailing,
        ]),
        const SizedBox(height: 6),
        child,
      ]);
}

/// Google "G" logo in its four colours (Login.dc.html).
class GoogleLogo extends StatelessWidget {
  const GoogleLogo({super.key, this.size = 18});

  final double size;

  static const _parts = [
    (Color(0xFF4285F4), 'M22 12.2c0-.7-.1-1.4-.2-2H12v3.8h5.6a4.8 4.8 0 01-2.1 3.1v2.6h3.4c2-1.8 3.1-4.5 3.1-7.5z'),
    (Color(0xFF34A853), 'M12 22c2.8 0 5.2-.9 6.9-2.5l-3.4-2.6c-.9.6-2.1 1-3.5 1-2.7 0-5-1.8-5.8-4.3H2.7v2.7A10 10 0 0012 22z'),
    (Color(0xFFFBBC05), 'M6.2 13.6a6 6 0 010-3.9V7H2.7a10 10 0 000 9z'),
    (Color(0xFFEA4335), 'M12 6c1.5 0 2.9.5 4 1.5l3-3A10 10 0 002.7 7l3.5 2.7C7 7.8 9.3 6 12 6z'),
  ];

  @override
  Widget build(BuildContext context) => ExcludeSemantics(child: CustomPaint(size: Size.square(size), painter: _GooglePainter()));
}

class _GooglePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    for (final (c, d) in GoogleLogo._parts) {
      canvas.drawPath(svgPath(d), Paint()..color = c);
    }
  }

  @override
  bool shouldRepaint(_GooglePainter oldDelegate) => false;
}
