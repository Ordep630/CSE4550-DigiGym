import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/grocery_amount.dart';
import '../theme/digigym_dashboard_theme.dart';
import 'dashboard_glass_card.dart';
import 'duo_popup_surface.dart';

/// The same bounded, grouped picker is used for every grocery origin.
class GroceryUnitSelector extends StatelessWidget {
  const GroceryUnitSelector({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });
  final GroceryUnit value;
  final ValueChanged<GroceryUnit> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(48, 56),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    onPressed: !enabled
        ? null
        : () async {
            final unit = await showDialog<GroceryUnit>(
              context: context,
              builder: (_) => _GroceryUnitPicker(selected: value),
            );
            if (context.mounted && unit != null) onChanged(unit);
          },
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Unit', style: Theme.of(context).textTheme.bodySmall),
              Text(value.label, key: const ValueKey('grocery-current-unit')),
            ],
          ),
        ),
        const Icon(Icons.expand_more),
      ],
    ),
  );
}

class _GroceryUnitPicker extends StatefulWidget {
  const _GroceryUnitPicker({required this.selected});
  final GroceryUnit selected;
  @override
  State<_GroceryUnitPicker> createState() => _GroceryUnitPickerState();
}

class _GroceryUnitPickerState extends State<_GroceryUnitPicker> {
  final _scroll = ScrollController();
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final available = math.max(
      100.0,
      media.size.height - media.viewInsets.bottom - media.padding.vertical - 40,
    );
    final accent = DigiGymSurfaces.of(context).accent;
    return PrimaryScrollController(
      controller: _scroll,
      child: Dialog(
        key: const ValueKey('grocery-unit-picker'),
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(20),
        constraints: BoxConstraints(
          maxWidth: 360,
          maxHeight: math.min(380, available),
        ),
        child: DuoPopupSurface(
          surface: DashboardGlassCard(
            key: const ValueKey('grocery-unit-picker-surface'),
            backdropSigma: 14,
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Choose unit',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close unit picker',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: Scrollbar(
                    controller: _scroll,
                    thumbVisibility: true,
                    child: ListView(
                      key: const ValueKey('grocery-unit-options'),
                      primary: true,
                      shrinkWrap: true,
                      padding: const EdgeInsets.only(bottom: 8),
                      children: [
                        for (final group in GroceryUnitGroup.values)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  group.label,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    for (final unit in GroceryUnit.values.where(
                                      (u) => u.group == group,
                                    ))
                                      ChoiceChip(
                                        key: ValueKey(
                                          'grocery-unit-${unit.name}',
                                        ),
                                        label: Text(unit.label),
                                        selected: unit == widget.selected,
                                        selectedColor: accent.withValues(
                                          alpha: .15,
                                        ),
                                        materialTapTargetSize:
                                            MaterialTapTargetSize.padded,
                                        onSelected: (_) =>
                                            Navigator.pop(context, unit),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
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
