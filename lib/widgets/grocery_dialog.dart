import 'package:flutter/material.dart';

import 'digigym_dialog.dart';
import '../theme/groceries_theme.dart';

/// A grocery overlay owns keyboard scrolling independently of the list behind it.
class GroceryDialog extends StatefulWidget {
  final String title;
  final Widget content;
  final List<Widget> actions;
  final bool translucentSurface;
  const GroceryDialog({
    super.key,
    required this.title,
    required this.content,
    required this.actions,
    this.translucentSurface = false,
  });
  @override
  State<GroceryDialog> createState() => _GroceryDialogState();
}

class _GroceryDialogState extends State<GroceryDialog> {
  final _scroll = ScrollController();
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PrimaryScrollController(
    controller: _scroll,
    child: GroceriesTheme(
      child: DigiGymDialog(
        title: widget.title,
        content: widget.content,
        actions: widget.actions,
        translucentSurface: widget.translucentSurface,
      ),
    ),
  );
}
