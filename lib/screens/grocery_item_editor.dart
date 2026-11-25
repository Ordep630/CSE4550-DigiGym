import 'package:flutter/material.dart';

import '../models/grocery_amount.dart';
import '../models/grocery_item.dart';
import '../models/meal.dart';
import '../services/grocery_list_controller.dart';
import '../widgets/grocery_dialog.dart';

Future<GroceryItem?> addGroceryWithDuplicateCheck(
  BuildContext context,
  GroceryListController controller,
  String name,
  GroceryAmount amount,
  GroceryCategory category, {
  String? catalogId,
}) async {
  final existing = controller.duplicate(name, amount, catalogId: catalogId);
  if (existing != null) {
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => GroceryDialog(
        translucentSurface: Theme.of(context).brightness == Brightness.light,
        title: 'Already on your list',
        content: Text(
          '${existing.name}: ${existing.quantityLabel}. Increase by ${amount.label}? The checkbox will stay as it is.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'separate'),
            child: const Text('Add separately'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, 'increase'),
            child: const Text('Increase amount'),
          ),
        ],
      ),
    );
    if (choice == null || !context.mounted) return null;
    if (choice == 'increase') {
      return controller.edit(
        existing.id,
        name: existing.name,
        amount: existing.amount!.plus(amount)!,
        category: existing.category,
      );
    }
  }
  return controller.addItem(name, amount, category, catalogId: catalogId);
}

Future<GroceryItem?> showGroceryItemEditor(
  BuildContext context,
  GroceryListController controller, {
  GroceryItem? item,
  String? name,
  GroceryAmount? amount,
  GroceryCategory? category,
  String? catalogId,
}) => showDialog<GroceryItem>(
  context: context,
  builder: (_) => _GroceryItemEditor(
    controller: controller,
    item: item,
    name: name,
    amount: amount,
    category: category,
    catalogId: catalogId,
  ),
);

class _GroceryItemEditor extends StatefulWidget {
  final GroceryListController controller;
  final GroceryItem? item;
  final String? name;
  final GroceryAmount? amount;
  final GroceryCategory? category;
  final String? catalogId;
  const _GroceryItemEditor({
    required this.controller,
    this.item,
    this.name,
    this.amount,
    this.category,
    this.catalogId,
  });
  @override
  State<_GroceryItemEditor> createState() => _GroceryItemEditorState();
}

class _GroceryItemEditorState extends State<_GroceryItemEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(
    text: widget.item?.name ?? widget.name ?? '',
  );
  late final _amount = TextEditingController(
    text: initialAmount?.number ?? '1',
  );
  GroceryAmount? get initialAmount =>
      widget.item?.amount ??
      widget.amount ??
      (widget.item?.quantities.isNotEmpty == true
          ? GroceryAmount.ingredient(widget.item!.quantities.first)
          : null);
  late GroceryUnit _unit = initialAmount?.unit ?? GroceryUnit.count;
  late GroceryCategory _category =
      widget.item?.category ?? widget.category ?? GroceryCategory.pantry;
  bool _saving = false;
  String? _error;
  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final amount = GroceryAmount.parse(_amount.text, _unit)!;
      final result = widget.item == null
          ? await addGroceryWithDuplicateCheck(
              context,
              widget.controller,
              _name.text,
              amount,
              _category,
              catalogId: widget.catalogId,
            )
          : widget.controller.edit(
              widget.item!.id,
              name: _name.text,
              amount: amount,
              category: _category,
            );
      await widget.controller.flush();
      if (!mounted) return;
      if (result != null) Navigator.pop(context, result);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not change this item. Please retry.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GroceryDialog(
    title: widget.item == null ? 'Add grocery item' : 'Edit grocery item',
    translucentSurface: Theme.of(context).brightness == Brightness.light,
    content: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            key: const ValueKey('grocery-custom-name'),
            controller: _name,
            maxLength: 80,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Item name'),
            validator: (v) =>
                (v ?? '').trim().isEmpty ? 'Enter an item name.' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const ValueKey('grocery-custom-quantity'),
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Quantity'),
            validator: (v) => GroceryAmount.parse(v ?? '', _unit) == null
                ? 'Use a positive number, up to 3 decimal places.'
                : null,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<GroceryUnit>(
            key: const ValueKey('grocery-unit'),
            initialValue: _unit,
            isExpanded: true,
            itemHeight: null,
            decoration: const InputDecoration(labelText: 'Unit'),
            items: [
              for (final u
                  in initialAmount?.unit.compatible ?? GroceryUnit.values)
                DropdownMenuItem(value: u, child: Text(u.label)),
            ],
            // Selecting a new unit keeps the typed number: this is a user's purchase
            // instruction, never an inferred ingredient density or package yield.
            onChanged: (v) => setState(() => _unit = v!),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<GroceryCategory>(
            key: const ValueKey('grocery-edit-category'),
            initialValue: _category,
            isExpanded: true,
            itemHeight: null,
            decoration: const InputDecoration(labelText: 'Category'),
            items: [
              for (final c in GroceryCategory.values)
                DropdownMenuItem(value: c, child: Text(c.label)),
            ],
            onChanged: (v) => setState(() => _category = v!),
          ),
          if (_error != null) Text(_error!),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        key: const ValueKey('grocery-save-item'),
        onPressed: _saving ? null : _save,
        child: Text(widget.item == null ? 'Add item' : 'Save item'),
      ),
    ],
  );
}
