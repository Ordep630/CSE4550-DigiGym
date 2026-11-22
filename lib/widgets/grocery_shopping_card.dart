import 'package:flutter/material.dart';

import 'dashboard_glass_card.dart';
import 'digigym_form_components.dart';

/// Shopping progress uses the full controller list, independently of filters.
class GroceryShoppingCard extends StatelessWidget {
  final int purchased;
  final int total;
  final VoidCallback onAddItem;
  final String sessionNotice;

  const GroceryShoppingCard({
    super.key,
    required this.purchased,
    required this.total,
    required this.onAddItem,
    required this.sessionNotice,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final ink = theme.colorScheme.onSurface;
    final muted = theme.colorScheme.onSurfaceVariant;
    final progress = total == 0 ? 0.0 : purchased / total;
    return DashboardGlassCard(
      padding: EdgeInsets.zero,
      cornerRadius: 24,
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: LayoutBuilder(
                  builder: (context, constraints) => Align(
                    alignment: Alignment.topRight,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12, right: 6),
                      child: Transform.translate(
                        // The PNG's transparent margin leaves room to move the
                        // basket right; reduce the shift on narrower cards.
                        offset: Offset(
                          (constraints.maxWidth * .08).clamp(0.0, 30.0),
                          -12,
                        ),
                        child: Opacity(
                          opacity: dark ? .14 : .18,
                          child: Image.asset(
                            'assets/images/grocery_basket_approved.png',
                            key: const ValueKey('grocery-basket-watermark'),
                            width: constraints.maxWidth * .55,
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.high,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'YOUR SHOPPING LIST',
                  style: theme.textTheme.labelMedium?.copyWith(
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w600,
                    color: muted,
                  ),
                ),
                const SizedBox(height: 17),
                Semantics(
                  label: '$purchased of $total items purchased',
                  excludeSemantics: true,
                  child: Wrap(
                    key: const ValueKey('grocery-purchased-count'),
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '$purchased / $total',
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontSize: 32,
                          fontWeight: FontWeight.w600,
                          color: ink,
                        ),
                      ),
                      Text(
                        'items purchased',
                        style: theme.textTheme.bodyMedium?.copyWith(color: ink),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 17),
                LinearProgressIndicator(
                  key: const ValueKey('grocery-shopping-progress'),
                  value: progress,
                  color: dark
                      ? const Color(0xFFAA83EB)
                      : const Color(0xFF7952AD),
                  backgroundColor: ink.withValues(alpha: .10),
                  borderRadius: BorderRadius.circular(20),
                  minHeight: 9,
                  semanticsLabel:
                      'Grocery purchases: $purchased of $total items',
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        '$purchased purchased',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '${total - purchased} remaining',
                        textAlign: TextAlign.right,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 13),
                Divider(height: 1, color: ink.withValues(alpha: .1)),
                const SizedBox(height: 12),
                DigiGymPrimaryButton(
                  key: const ValueKey('grocery-add'),
                  label: 'Add Item',
                  icon: Icons.add_rounded,
                  onPressed: onAddItem,
                ),
                const SizedBox(height: 10),
                Text(
                  'Based on your recommended meals. $sessionNotice',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 11,
                    color: muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
