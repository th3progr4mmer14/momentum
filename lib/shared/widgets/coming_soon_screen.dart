import 'package:flutter/material.dart';

import '../../l10n/l10n_x.dart';
import 'empty_state.dart';
import 'page_header.dart';

/// Pestaña que todavía no existe: "Próximamente" y qué habrá ahí.
class ComingSoonScreen extends StatelessWidget {
  final String title;
  final String hint;
  final Widget illustration;
  final Widget? action;

  const ComingSoonScreen({
    super.key,
    required this.title,
    required this.hint,
    required this.illustration,
    this.action,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          PageHeader(title: title),
          Expanded(
            child: EmptyState(
              icon: Icons.hourglass_empty_rounded,
              illustration: illustration,
              title: context.l10n.comingSoon,
              subtitle: hint,
              action: action,
            ),
          ),
        ],
      ),
    ),
  );
}
