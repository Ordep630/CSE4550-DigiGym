import 'package:flutter/material.dart';

/// The existing vector master's lettering, exported without its dumbbell.
/// Home and login continue using their approved combined artwork.
class DigiGymPlanWordmark extends StatelessWidget {
  const DigiGymPlanWordmark({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'DigiGym Plan',
    excludeSemantics: true,
    child: Wrap(
      spacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Image.asset(
          'assets/branding/digigym_wordmark_${Theme.of(context).brightness.name}.png',
          key: const ValueKey('workout-plan-wordmark'),
          width: 88,
          height: 20,
          filterQuality: FilterQuality.low,
        ),
        Text(
          'Plan',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}
