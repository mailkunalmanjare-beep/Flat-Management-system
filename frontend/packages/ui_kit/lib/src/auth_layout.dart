import 'package:flutter/material.dart';

import 'card.dart';
import 'theme.dart';

/// Login / sign-up layout (uiux.md §7): ≥ 1024 px split screen with a blue gradient panel
/// on the left and the form card on the right; below that, the form card only.
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.productName,
    required this.tagline,
    required this.child,
  });

  final String productName;
  final String tagline;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final form = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: AppCard(padding: const EdgeInsets.all(32), child: child),
        ),
      ),
    );

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, c) {
          if (c.maxWidth < 1024) return form;
          return Row(
            children: [
              Expanded(
                child: Container(
                  decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
                  padding: const EdgeInsets.all(48),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(productName,
                          style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w600, color: Colors.white)),
                      const SizedBox(height: 12),
                      Text(tagline, style: const TextStyle(fontSize: 18, color: Colors.white)),
                    ],
                  ),
                ),
              ),
              Expanded(child: form),
            ],
          );
        },
      ),
    );
  }
}
