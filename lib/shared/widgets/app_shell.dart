import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_tokens.dart';
import '../../l10n/l10n_x.dart';
import 'app_menu.dart';
import 'app_scaffold.dart';

/// Una pestaña principal.
class AppTab {
  final String route;
  final IconData icon;
  final IconData selectedIcon;
  final String Function(AppLocalizations l) label;

  const AppTab({
    required this.route,
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });
}

/// Marco de las pestañas: barra flotante en móvil, menú lateral en pantallas
/// anchas. Cada pestaña conserva su estado (StatefulShellRoute).
class AppShell extends StatelessWidget {
  final StatefulNavigationShell shell;
  final List<AppTab> tabs;

  const AppShell({super.key, required this.shell, required this.tabs});

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= AppScaffold.wideBreakpoint;

    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            SizedBox(
              width: 280,
              child: Material(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                child: AppMenu(
                  currentRoute: tabs[shell.currentIndex].route,
                  closeOnTap: false,
                ),
              ),
            ),
            Expanded(child: shell),
          ],
        ),
      );
    }

    // extendBody: el contenido pasa por debajo de la barra y la altura de
    // esta llega a cada pantalla como MediaQuery.padding.bottom.
    return Scaffold(
      extendBody: true,
      body: shell,
      bottomNavigationBar: _FloatingNavBar(
        tabs: tabs,
        index: shell.currentIndex,
        // Tocar la pestaña activa la regresa a su inicio.
        onTap: (i) =>
            shell.goBranch(i, initialLocation: i == shell.currentIndex),
      ),
    );
  }
}

class _FloatingNavBar extends StatelessWidget {
  final List<AppTab> tabs;
  final int index;
  final ValueChanged<int> onTap;

  const _FloatingNavBar({
    required this.tabs,
    required this.index,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const radius = BorderRadius.all(Radius.circular(34));
    final safe = MediaQuery.viewPaddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 8, 20, math.max(12, safe - 8)),
      child: Align(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: AppShadows.floating(theme.brightness),
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                child: Material(
                  color: scheme.surfaceContainerHigh.withValues(alpha: 0.78),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.3,
                      child: Row(
                        children: [
                          for (final (i, tab) in tabs.indexed)
                            Expanded(
                              child: _NavItem(
                                tab: tab,
                                selected: i == index,
                                onTap: () => onTap(i),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final AppTab tab;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fg = selected ? scheme.onPrimary : scheme.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      child: AnimatedContainer(
        duration: AppMotion.of(context, AppMotion.medium),
        curve: AppMotion.curve,
        decoration: BoxDecoration(
          color: selected
              ? scheme.primary
              : scheme.primary.withValues(alpha: 0),
          borderRadius: BorderRadius.circular(28),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(selected ? tab.selectedIcon : tab.icon, color: fg),
                const SizedBox(height: 2),
                Text(
                  tab.label(context.l10n),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: fg,
                    fontWeight: selected ? FontWeight.w700 : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
