import 'package:flutter/material.dart';

/// Shared dashboard surface. Actions keep the existing membership/board flows.
class DewanyahDashboardCard extends StatelessWidget {
  const DewanyahDashboardCard(
      {super.key,
      required this.title,
      required this.subtitle,
      required this.icon,
      this.onTap});
  final String title, subtitle;
  final IconData icon;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: Ink(
          decoration: BoxDecoration(
              gradient: const LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [Color(0xFF183E4E), Color(0xFF0E2537)]),
              border: Border.all(color: const Color(0xFF3A596A)),
              borderRadius: BorderRadius.circular(22)),
          child: InkWell(
              onTap: onTap,
              child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(textDirection: TextDirection.ltr, children: [
                    Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: .06)),
                        child: Icon(icon,
                            size: 27, color: const Color(0xFFF5AE42))),
                    const SizedBox(width: 14),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                          Text(title,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800)),
                          const SizedBox(height: 5),
                          Text(subtitle,
                              style: const TextStyle(
                                  color: Color(0xFFB0C1CA),
                                  fontSize: 13,
                                  height: 1.45)),
                        ])),
                    if (onTap != null) ...[
                      const SizedBox(width: 8),
                      const Icon(Icons.chevron_left, color: Colors.white)
                    ],
                  ])))));
}
