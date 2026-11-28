import '../generated/protocol.dart';

final List<MealOption> mealOptions = [
  MealOption(
    id: 'chicken-rice',
    name: 'Chicken Rice Bowl',
    description: 'Cooked chicken and rice with steamed broccoli and olive oil.',
    serving: '1 bowl',

    supportedGoals: [
      FitnessGoal.buildMuscle,
      FitnessGoal.gainWeight,
    ],

    compatibleDiets: [
      'No Preference',
      'High Protein',
    ],

    ingredients: [
      MealIngredientOption(
        id: 'chicken-cooked',
        name: 'Chicken breast (cooked)',
        amount: 150,
        unit: IngredientUnit.gram,
      ),

      MealIngredientOption(
        id: 'rice-cooked',
        name: 'Rice (cooked)',
        amount: 200,
        unit: IngredientUnit.gram,
      ),

      MealIngredientOption(
        id: 'broccoli',
        name: 'Broccoli (steamed)',
        amount: 100,
        unit: IngredientUnit.gram,
      ),

      MealIngredientOption(
        id: 'olive-oil',
        name: 'Olive Oil',
        amount: 5,
        unit: IngredientUnit.gram,
      ),
    ],

    calories: 590,
    carbohydrateGrams: 63,
    proteinGrams: 56,
    fatGrams: 15,
  ),

  MealOption(
    id: 'yogurt-oats',
    name: 'Greek Yogurt & Oats',
    description:
        'Plain yogurt with oats and berries. Soak oats before serving.',
    serving: '1 bowl',
    supportedGoals: [
      FitnessGoal.loseWeight,
      FitnessGoal.maintainWeight,
      FitnessGoal.buildMuscle,
      FitnessGoal.gainWeight,
    ],
    compatibleDiets: [
      'No Preference',
      'Vegetarian',
      'High Protein',
    ],
    ingredients: [
      MealIngredientOption(
        id: 'greek-yogurt',
        name: 'Plain nonfat Greek yogurt',
        amount: 250,
        unit: IngredientUnit.gram,
      ),

      MealIngredientOption(
        id: 'oats-dry',
        name: 'Oats (dry)',
        amount: 50,
        unit: IngredientUnit.gram,
      ),

      MealIngredientOption(
        id: 'berries',
        name: 'Mixed berries',
        amount: 100,
        unit: IngredientUnit.gram,
      ),
    ],
    calories: 390,
    carbohydrateGrams: 56,
    proteinGrams: 33,
    fatGrams: 4,
  ),

  MealOption(
    id: 'lentil-quinoa',
    name: 'Lentil & Quinoa Bowl',
    description: 'Cooked lentils and quinoa with wilted spinach.',
    serving: '1 bowl',
    supportedGoals: [
      FitnessGoal.loseWeight,
      FitnessGoal.maintainWeight,
      FitnessGoal.buildMuscle,
      FitnessGoal.gainWeight,
    ],
    compatibleDiets: [
      'No Preference',
      'Vegetarian',
      'Vegan',
    ],
    ingredients: [
      MealIngredientOption(
        id: 'lentils-cooked',
        name: 'Lentils (cooked)',
        amount: 200,
        unit: IngredientUnit.gram,
      ),

      MealIngredientOption(
        id: 'quinoa-cooked',
        name: 'Quinoa (cooked)',
        amount: 150,
        unit: IngredientUnit.gram,
      ),

      MealIngredientOption(
        id: 'spinach',
        name: 'Spinach',
        amount: 100,
        unit: IngredientUnit.gram,
      ),

      MealIngredientOption(
        id: 'olive-oil',
        name: 'Olive oil',
        amount: 5,
        unit: IngredientUnit.gram,
      ),
    ],
    calories: 480,
    carbohydrateGrams: 76,
    proteinGrams: 27,
    fatGrams: 10,
  ),

  MealOption(
    id: 'tofu-edamame-rice',
    name: 'Tofu Edamame Rice Bowl',
    description:
        'Baked tofu and edamame served over brown rice with vegetables.',
    serving: '1 bowl',
    supportedGoals: [
      FitnessGoal.loseWeight,
      FitnessGoal.maintainWeight,
      FitnessGoal.buildMuscle,
      FitnessGoal.gainWeight,
    ],
    compatibleDiets: ['Vegan', 'Vegetarian', 'No Preference'],
    ingredients: [
      MealIngredientOption(
        id: 'tofu-bowl-tofu',
        name: 'Firm tofu',
        amount: 150,
        unit: IngredientUnit.gram,
      ),
      MealIngredientOption(
        id: 'tofu-bowl-edamame',
        name: 'Shelled edamame',
        amount: 75,
        unit: IngredientUnit.gram,
      ),
      MealIngredientOption(
        id: 'tofu-bowl-rice',
        name: 'Brown rice (cooked)',
        amount: 150,
        unit: IngredientUnit.gram,
      ),
      MealIngredientOption(
        id: 'tofu-bowl-vegetables',
        name: 'Mixed vegetables',
        amount: 100,
        unit: IngredientUnit.gram,
      ),
    ],
    calories: 510,
    carbohydrateGrams: 57,
    proteinGrams: 34,
    fatGrams: 17,
  ),

  MealOption(
    id: 'mediterranean-chickpea-salad',
    name: 'Mediterranean Chickpea Salad',
    description:
        'Chickpeas, cucumber, tomatoes, red onion, avocado, and lemon dressing.',
    serving: '1 salad bowl',
    supportedGoals: [
      FitnessGoal.loseWeight,
      FitnessGoal.maintainWeight,
      FitnessGoal.buildMuscle,
      FitnessGoal.gainWeight,
    ],
    compatibleDiets: ['Vegan', 'Vegetarian', 'No Preference'],
    ingredients: [
      MealIngredientOption(
        id: 'med-salad-chickpeas',
        name: 'Chickpeas (cooked)',
        amount: 150,
        unit: IngredientUnit.gram,
      ),
      MealIngredientOption(
        id: 'med-salad-cucumber',
        name: 'Cucumber',
        amount: 75,
        unit: IngredientUnit.gram,
      ),
      MealIngredientOption(
        id: 'med-salad-tomato',
        name: 'Tomatoes',
        amount: 75,
        unit: IngredientUnit.gram,
      ),
      MealIngredientOption(
        id: 'med-salad-onion',
        name: 'Red onion',
        amount: 20,
        unit: IngredientUnit.gram,
      ),
      MealIngredientOption(
        id: 'med-salad-avocado',
        name: 'Avocado',
        amount: 40,
        unit: IngredientUnit.gram,
      ),
      MealIngredientOption(
        id: 'med-salad-lemon',
        name: 'Lemon juice',
        amount: 10,
        unit: IngredientUnit.milliliter,
      ),
    ],
    calories: 380,
    carbohydrateGrams: 48,
    proteinGrams: 15,
    fatGrams: 16,
  ),

  MealOption(
    id: 'vegan-teriyaki-tofu-stir-fry',
    name: 'Vegan Teriyaki Tofu Stir-Fry',
    description:
        'Tofu stir-fried with broccoli, carrots, snap peas, and brown rice in a low-sodium teriyaki sauce.',
    serving: '1 bowl',
    supportedGoals: [
      FitnessGoal.loseWeight,
      FitnessGoal.maintainWeight,
      FitnessGoal.buildMuscle,
      FitnessGoal.gainWeight,
    ],
    compatibleDiets: ['Vegan', 'Vegetarian', 'No Preference'],
    ingredients: [
      MealIngredientOption(
        id: 'teriyaki-tofu',
        name: 'Firm tofu',
        amount: 150,
        unit: IngredientUnit.gram,
      ),
      MealIngredientOption(
        id: 'teriyaki-broccoli',
        name: 'Broccoli',
        amount: 75,
        unit: IngredientUnit.gram,
      ),
      MealIngredientOption(
        id: 'teriyaki-carrots',
        name: 'Carrots',
        amount: 50,
        unit: IngredientUnit.gram,
      ),
      MealIngredientOption(
        id: 'teriyaki-snap-peas',
        name: 'Snap peas',
        amount: 50,
        unit: IngredientUnit.gram,
      ),
      MealIngredientOption(
        id: 'teriyaki-brown-rice',
        name: 'Brown rice (cooked)',
        amount: 150,
        unit: IngredientUnit.gram,
      ),
      MealIngredientOption(
        id: 'teriyaki-sauce',
        name: 'Low-sodium teriyaki sauce',
        amount: 20,
        unit: IngredientUnit.milliliter,
      ),
    ],
    calories: 440,
    carbohydrateGrams: 55,
    proteinGrams: 28,
    fatGrams: 14,
  ),

  MealOption(
    id: 'spinach-strawberry-feta-salad',
    name: 'Spinach Strawberry Feta Salad',
    description:
        'Fresh spinach, strawberries, feta cheese, walnuts, and balsamic dressing.',
    serving: '1 salad bowl',
    supportedGoals: [
      FitnessGoal.loseWeight,
      FitnessGoal.maintainWeight,
      FitnessGoal.buildMuscle,
      FitnessGoal.gainWeight,
    ],
    compatibleDiets: ['Vegetarian', 'No Preference'],
    ingredients: [
      MealIngredientOption(
        id: 'strawberry-salad-spinach',
        name: 'Fresh spinach',
        amount: 75,
        unit: IngredientUnit.gram,
      ),
      MealIngredientOption(
        id: 'strawberry-salad-strawberries',
        name: 'Strawberries',
        amount: 100,
        unit: IngredientUnit.gram,
      ),
      MealIngredientOption(
        id: 'strawberry-salad-feta',
        name: 'Feta cheese',
        amount: 40,
        unit: IngredientUnit.gram,
      ),
      MealIngredientOption(
        id: 'strawberry-salad-walnuts',
        name: 'Walnuts',
        amount: 15,
        unit: IngredientUnit.gram,
      ),
      MealIngredientOption(
        id: 'strawberry-salad-dressing',
        name: 'Balsamic dressing',
        amount: 15,
        unit: IngredientUnit.milliliter,
      ),
    ],
    calories: 320,
    carbohydrateGrams: 25,
    proteinGrams: 11,
    fatGrams: 21,
  ),

  MealOption(
    id: 'salmon-brown-rice',
    name: 'Salmon Brown Rice Plate',
    description: 'Baked salmon with brown rice and roasted asparagus.',
    serving: '1 plate',
    supportedGoals: [
      FitnessGoal.loseWeight,
      FitnessGoal.maintainWeight,
      FitnessGoal.buildMuscle,
      FitnessGoal.gainWeight,
    ],
    compatibleDiets: ['No Preference'],
    ingredients: [
      MealIngredientOption(
        id: 'salmon-plate-salmon',
        name: 'Salmon (cooked)',
        amount: 140,
        unit: IngredientUnit.gram,
      ),
      MealIngredientOption(
        id: 'salmon-plate-rice',
        name: 'Brown rice (cooked)',
        amount: 150,
        unit: IngredientUnit.gram,
      ),
      MealIngredientOption(
        id: 'salmon-plate-asparagus',
        name: 'Asparagus',
        amount: 100,
        unit: IngredientUnit.gram,
      ),
      MealIngredientOption(
        id: 'salmon-plate-lemon',
        name: 'Lemon juice',
        amount: 10,
        unit: IngredientUnit.milliliter,
      ),
    ],
    calories: 520,
    carbohydrateGrams: 43,
    proteinGrams: 38,
    fatGrams: 21,
  ),

  MealOption(
    id: 'lemon-herb-chicken-sweet-potato',
    name: 'Lemon Herb Chicken with Roasted Sweet Potatoes',
    description:
        'Baked chicken breast with roasted sweet potatoes, broccoli, lemon, garlic, and herbs.',
    serving: '1 plate',
    supportedGoals: [
      FitnessGoal.loseWeight,
      FitnessGoal.maintainWeight,
      FitnessGoal.buildMuscle,
      FitnessGoal.gainWeight,
    ],
    compatibleDiets: ['No Preference', 'High Protein'],
    ingredients: [
      MealIngredientOption(
        id: 'lemon-chicken-breast',
        name: 'Chicken breast (cooked)',
        amount: 140,
        unit: IngredientUnit.gram,
      ),
      MealIngredientOption(
        id: 'lemon-chicken-sweet-potato',
        name: 'Sweet potato (roasted)',
        amount: 150,
        unit: IngredientUnit.gram,
      ),
      MealIngredientOption(
        id: 'lemon-chicken-broccoli',
        name: 'Broccoli',
        amount: 100,
        unit: IngredientUnit.gram,
      ),
      MealIngredientOption(
        id: 'lemon-chicken-lemon',
        name: 'Lemon juice',
        amount: 10,
        unit: IngredientUnit.milliliter,
      ),
      MealIngredientOption(
        id: 'lemon-chicken-garlic',
        name: 'Garlic',
        amount: 5,
        unit: IngredientUnit.gram,
      ),
    ],
    calories: 410,
    carbohydrateGrams: 42,
    proteinGrams: 39,
    fatGrams: 9,
  ),
];
