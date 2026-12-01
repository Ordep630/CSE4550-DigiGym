import 'package:flutter/material.dart';

/// The same card-free, naturally sized empty-state hierarchy as Duo Meals.
class GroceryEmptyState extends StatelessWidget {
  const GroceryEmptyState.shopping({super.key}) : saved = false;
  const GroceryEmptyState.saved({super.key}) : saved = true;
  final bool saved;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              saved
                  ? Icons.playlist_add_check_rounded
                  : Icons.shopping_basket_outlined,
              size: 36,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(
              saved ? 'No Saved Lists' : 'Your List Is Empty',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              saved
                  ? 'Save a shopping list to reuse it later.'
                  : 'Add groceries to get started.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
