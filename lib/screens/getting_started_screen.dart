import 'package:flutter/material.dart';

import '../theme/digigym_dashboard_theme.dart';
import '../widgets/dashboard_glass_card.dart';
import '../widgets/profile_components.dart';

class GettingStartedScreen extends StatelessWidget {
  const GettingStartedScreen({super.key, this.embedded = false});
  final bool embedded;

  static const sections = [
    (
      'Home',
      Icons.home_outlined,
      'See your saved fitness information, calorie goal, weekly schedule, and available activity summaries in one place. Tap a summary to open its related screen.',
    ),
    (
      'Workout',
      Icons.fitness_center_rounded,
      'My Plan recommends a workout using your saved fitness preferences. Browse Exercises and More Workouts, and open View Plan for instructions. Use Start Workout to begin the timer, pause or resume as needed, then Finish and Save to record it. History lets you review saved workouts. Saving with this original timer workflow does not record individual sets.',
    ),
    (
      'Meals',
      Icons.restaurant_rounded,
      'Food Diary records what you actually eat. Add food and its portion to see calorie, protein, carbohydrate, and fat totals for the selected day. Totals depend on your entries; DigiGym does not automatically know what you ate. Discover offers meal ideas, and My Plans lets you create and manage meal plans. Planning a meal does not log it as eaten.',
    ),
    (
      'Groceries',
      Icons.shopping_basket_outlined,
      'Review ingredients suggested by your recommended meals, add your own items, and check purchases off. Use All, To Buy, or Purchased with the category menu to narrow the list. Remove an item with the × button; Undo can bring it back. Shopping-list edits last only for the current signed-in app session and do not sync across devices.',
    ),
    (
      'Profile',
      Icons.person_outline_rounded,
      'Edit supported fitness information, choose Dark, Light, or Follow System appearance, and manage Preferences. Open Profile Details and tap Edit Photo to choose, crop, preview, replace, or remove a device-local picture. Your picture is saved separately for this account. Revisit this guide through Help & Support, or use Log Out to sign out.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[..._sections(context)];
    return embedded
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          )
        : ProfileDestinationScaffold(
            title: 'Help & Support',
            child: ListView(
              padding: ProfileDestinationViewport.scrollPadding(context),
              children: children,
            ),
          );
  }

  List<Widget> _sections(BuildContext context) => [
    DashboardGlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Welcome to DigiGym',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'Recommend. Log. Visualize.',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          const Text(
            'Discover recommended workouts and meals, record your activity, and follow your fitness goals. Start with the sections below.',
          ),
        ],
      ),
    ),
    const SizedBox(height: 16),
    Text('Getting Started', style: Theme.of(context).textTheme.titleLarge),
    const SizedBox(height: 10),
    for (final (title, icon, text) in sections) ...[
      DashboardGlassCard(
        padding: EdgeInsets.zero,
        child: ExpansionTile(
          key: PageStorageKey('getting-started-$title'),
          leading: Icon(icon, color: DigiGymSurfaces.of(context).accent),
          title: Text(title),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [Text(text)],
        ),
      ),
      const SizedBox(height: 10),
    ],
  ];
}
