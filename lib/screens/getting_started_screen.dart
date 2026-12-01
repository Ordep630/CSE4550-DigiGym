import '../config/platform_features.dart';

import 'dart:math' as math;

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

  static const duoGettingStartedTopics = [
    (
      'Home',
      Icons.home_outlined,
      [
        (
          'Daily progress',
          'Check logged calories and protein, and compare your progress with daily goals.',
        ),
        (
          'Workout time',
          "See today's planned workout time and tap it to open Workout.",
        ),
        ('Weekly schedule', 'Tap a day to preview its workout or rest day.'),
      ],
    ),
    (
      'Workout',
      Icons.fitness_center_rounded,
      [
        (
          "Today's workout",
          'Open your workout, expand exercises for instructions, and check off sets as you finish them.',
        ),
        (
          'Finish a workout',
          'Use the completion button when finished; Recovery & Mobility only needs Mark Workout Complete, without checking individual sets.',
        ),
        (
          'Recommended',
          'Do Today uses a routine for today only, while Add to Plan copies it into a custom plan.',
        ),
        (
          'My Plans',
          'Create a plan, choose exercises and weekdays, and set it active to use its schedule.',
        ),
      ],
    ),
    (
      'Meals',
      Icons.restaurant_rounded,
      [
        (
          'Food Diary & Quick Log',
          "Select a date, then log a planned meal with its green icon or enter food manually in Quick Log.",
        ),
        (
          'USDA search',
          "Tap the search icon in Quick Log's Food Name field and check the 100 g nutrition values before saving.",
        ),
        (
          'Recommended & My Plans',
          'Browse meal ideas, use Add to Plan to schedule a meal, or create and activate a plan in My Plans.',
        ),
        (
          'Food History',
          'Review the food entries you have logged, including their dates and nutrition.',
        ),
      ],
    ),
    (
      'Groceries',
      Icons.shopping_basket_outlined,
      [
        (
          'My Groceries',
          'Use Add Grocery to save your own ingredient in the food library.',
        ),
        (
          'Shopping List',
          "Tap + beside a library ingredient, or use a meal's Add to Shopping List action.",
        ),
        (
          'Purchases',
          'Check off bought items, filter the list, or remove items you no longer need.',
        ),
        (
          'Saved Lists',
          'Save a shopping list for later and load it when you need it again.',
        ),
      ],
    ),
    (
      'Profile',
      Icons.person_outline_rounded,
      [
        (
          'Edit Profile',
          'Update your details, fitness goal, and food preference.',
        ),
        (
          'Preferences',
          'Choose whether to show your email, confirm before workouts, and see workout or meal recommendations.',
        ),
        (
          'Appearance & goals',
          'Choose Light Mode, Dark Mode, or Follow System in App Appearance, and set daily targets in Nutrition Goals.',
        ),
        (
          'Account',
          'Use Change Password when available, or Log Out to sign out.',
        ),
      ],
    ),
  ];

  static const duoBasicsTopics = [
    (
      'Calories & Macros',
      Icons.local_fire_department_outlined,
      [
        ('Calories', 'Calories measure the energy in food.'),
        ('Protein', 'Protein helps your body build and repair itself.'),
        ('Carbs', 'Carbs give your body energy.'),
        ('Fat', 'Fat supports everyday body functions.'),
        (
          'Consumed vs Target',
          'Consumed shows what you have logged; Target is your daily goal, and protein, carbs, and fat are measured in grams.',
        ),
      ],
    ),
    (
      'Workout Basics',
      Icons.fitness_center_rounded,
      [
        ('Rep', 'One repetition is one complete movement, such as a squat.'),
        ('Set', 'A set is a group of repetitions performed together.'),
        ('Duration', 'Duration is the time to spend on a timed exercise.'),
        ('Rest', 'Rest is the pause between sets.'),
        (
          'Recovery Day',
          'Complete the gentler Recovery & Mobility workout with its completion button; a normal Rest Day has no workout to complete.',
        ),
      ],
    ),
    (
      'Plans & Progress',
      Icons.calendar_today_outlined,
      [
        (
          'Plan ahead',
          'Choose meals or workouts for specific days; adding them does not mean you have eaten or completed them.',
        ),
        (
          'Record what you did',
          'Log food after eating and confirm workout completion; browsing exercise instructions records no activity.',
        ),
        (
          'Review history',
          'Open Workout History for saved workouts and Food History for logged meals and food.',
        ),
      ],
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

  Widget _featureRows(
    BuildContext context,
    String topic,
    List<(String, String)> items,
  ) {
    final text = Theme.of(context).textTheme.bodyMedium;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, (label, explanation)) in items.indexed) ...[
          if (index > 0) const SizedBox(height: 8),
          Column(
            key: ValueKey(('help-feature', topic, label)),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(label, style: text?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(
                explanation,
                style: text?.copyWith(fontWeight: FontWeight.w400),
              ),
            ],
          ),
        ],
      ],
    );
  }

  List<Widget> _sections(BuildContext context) {
    final nativeDuo = DigiGymFeatures.currentWorkflows(context);
    final groups = [
      (
        'Getting Started',
        nativeDuo
            ? duoGettingStartedTopics
            : [
                for (final (title, icon, text) in sections)
                  (title, icon, [('', text)]),
              ],
      ),
      if (nativeDuo) ('Fitness & Nutrition Basics', duoBasicsTopics),
    ];
    return [
      Column(
        key: const ValueKey('help-welcome'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (nativeDuo)
            const _WelcomeHeading()
          else
            Text(
              'Welcome to DigiGym',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          const SizedBox(height: 8),
          if (!nativeDuo) ...[
            Text(
              'Recommend. Log. Visualize.',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
          ],
          Text(
            nativeDuo
                ? 'Everything you need to know about workouts, meals, groceries, and tracking your progress.'
                : 'Discover recommended workouts and meals, record your activity, and follow your fitness goals. Start with the sections below.',
          ),
        ],
      ),
      for (final (heading, topics) in groups) ...[
        const SizedBox(height: 16),
        Text(heading, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 10),
        for (final (title, icon, items) in topics) ...[
          DashboardGlassCard(
            padding: EdgeInsets.zero,
            child: ExpansionTile(
              key: PageStorageKey('getting-started-$title'),
              leading: Icon(icon, color: DigiGymSurfaces.of(context).accent),
              title: Text(title),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                if (nativeDuo)
                  _featureRows(context, title, items)
                else
                  Text(items.single.$2),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    ];
  }
}

class _WelcomeHeading extends StatelessWidget {
  const _WelcomeHeading();

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.titleLarge
        ?.copyWith(fontWeight: FontWeight.w600);
    final height = MediaQuery.textScalerOf(context)
        .scale(style?.fontSize ?? 22);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.min(constraints.maxWidth, height * 862 / 189);
        return Semantics(
          header: true,
          label: 'Welcome to DigiGym',
          excludeSemantics: true,
          child: Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Welcome to '),
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Image.asset(
                    'assets/branding/digigym_wordmark_${Theme.of(context).brightness.name}.png',
                    key: const ValueKey('help-digigym-wordmark'),
                    width: width,
                    height: width * 189 / 862,
                    filterQuality: FilterQuality.low,
                  ),
                ),
              ],
            ),
            key: const ValueKey('help-welcome-heading'),
            style: style,
          ),
        );
      },
    );
  }
}
