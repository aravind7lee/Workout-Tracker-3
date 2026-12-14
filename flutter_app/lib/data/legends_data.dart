class LegendProfile {
  final String id;
  final String name;
  final String category;
  final String achievement;
  final String titleTag;
  final String era;
  final String quote;
  final List<String> signatureMoves;
  final List<({String name, int sets, String reps, String muscle})>
      sampleWorkout;

  const LegendProfile({
    required this.id,
    required this.name,
    required this.category,
    required this.achievement,
    required this.titleTag,
    required this.era,
    required this.quote,
    required this.signatureMoves,
    required this.sampleWorkout,
  });
}

const List<LegendProfile> kLegendsCatalog = [
  LegendProfile(
    id: 'arnold',
    name: 'Arnold Schwarzenegger',
    category: 'Classic Legend',
    achievement: '7x Mr. Olympia',
    titleTag: 'The Austrian Oak',
    era: '1970s-1980s',
    quote:
        'The worst thing I can be is the same as everybody else. I hate that.',
    signatureMoves: [
      'Arnold Press',
      'Incline DB Press',
      'T-Bar Row',
      'Donkey Calf Raises',
    ],
    sampleWorkout: [
      (name: 'Barbell Bench Press', sets: 5, reps: '6-10', muscle: 'Chest'),
      (name: 'Incline Dumbbell Press', sets: 4, reps: '8-10', muscle: 'Chest'),
      (name: 'T-Bar Row', sets: 4, reps: '8-12', muscle: 'Back'),
      (name: 'Arnold Press', sets: 4, reps: '10-12', muscle: 'Shoulders'),
      (name: 'Barbell Curl', sets: 4, reps: '8-12', muscle: 'Arms'),
    ],
  ),
  LegendProfile(
    id: 'ronnie',
    name: 'Ronnie Coleman',
    category: 'Classic Legend',
    achievement: '8x Mr. Olympia',
    titleTag: 'King of Heavy Weight',
    era: '1990s-2000s',
    quote:
        'Everybody wants to be a bodybuilder, but nobody wants to lift no heavy-ass weights.',
    signatureMoves: [
      '800lb Deadlift',
      'Barbell Rows',
      'T-Bar Row',
      'Heavy DB Bench',
    ],
    sampleWorkout: [
      (name: 'Deadlift', sets: 4, reps: '5-8', muscle: 'Back'),
      (name: 'Barbell Row', sets: 4, reps: '8-10', muscle: 'Back'),
      (name: 'T-Bar Row', sets: 4, reps: '8-12', muscle: 'Back'),
      (name: 'Barbell Squat', sets: 4, reps: '6-8', muscle: 'Legs'),
      (name: 'Leg Press', sets: 4, reps: '10-12', muscle: 'Legs'),
    ],
  ),
  LegendProfile(
    id: 'mike',
    name: 'Mike Mentzer',
    category: 'Classic Legend',
    achievement: 'Heavy Duty Pioneer',
    titleTag: 'High Intensity Titan',
    era: '1970s-1980s',
    quote: 'The quality of training is more important than the quantity.',
    signatureMoves: [
      'Heavy Duty Incline Press',
      'Pre-Exhaust Pullovers',
      'Leg Extensions',
    ],
    sampleWorkout: [
      (name: 'Dumbbell Flyes', sets: 1, reps: '8-10', muscle: 'Chest'),
      (name: 'Incline Dumbbell Press', sets: 1, reps: '6-8', muscle: 'Chest'),
      (name: 'Lat Pulldown', sets: 1, reps: '6-8', muscle: 'Back'),
      (name: 'Leg Extension', sets: 1, reps: '8-12', muscle: 'Legs'),
      (name: 'Leg Press', sets: 1, reps: '8-12', muscle: 'Legs'),
    ],
  ),
  LegendProfile(
    id: 'jay',
    name: 'Jay Cutler',
    category: 'Classic Legend',
    achievement: '4x Mr. Olympia',
    titleTag: 'The Quad Stomp Icon',
    era: '2000s-2010s',
    quote: 'Success is usually the culmination of controlling failure.',
    signatureMoves: [
      'Quad Stomp Squats',
      'DB Pullovers',
      'FST-7 Cable Flyes',
    ],
    sampleWorkout: [
      (name: 'Barbell Squat', sets: 4, reps: '8-10', muscle: 'Legs'),
      (name: 'Hack Squat', sets: 4, reps: '10-12', muscle: 'Legs'),
      (name: 'Leg Extension', sets: 4, reps: '12-15', muscle: 'Legs'),
      (name: 'Romanian Deadlift', sets: 4, reps: '8-10', muscle: 'Legs'),
      (name: 'Standing Calf Raise', sets: 4, reps: '15-20', muscle: 'Legs'),
    ],
  ),
  LegendProfile(
    id: 'chris',
    name: 'Chris Bumstead (CBum)',
    category: 'Modern Influencer',
    achievement: '5x Classic Olympia Champ',
    titleTag: 'Classic Physique GOAT',
    era: '2010s-Present',
    quote:
        "It's not about being the biggest. It's about building the best version of yourself.",
    signatureMoves: [
      'Incline Smith Press',
      'Preacher Curls',
      'Hack Squat',
      'Romanian Deadlift',
    ],
    sampleWorkout: [
      (name: 'Incline Dumbbell Press', sets: 4, reps: '8-10', muscle: 'Chest'),
      (name: 'Cable Crossover', sets: 3, reps: '12-15', muscle: 'Chest'),
      (name: 'Hack Squat', sets: 4, reps: '8-10', muscle: 'Legs'),
      (name: 'Romanian Deadlift', sets: 3, reps: '8-10', muscle: 'Legs'),
      (name: 'Lateral Raises', sets: 4, reps: '12-15', muscle: 'Shoulders'),
    ],
  ),
  LegendProfile(
    id: 'david',
    name: 'David Laid',
    category: 'Modern Influencer',
    achievement: 'Transformation Icon',
    titleTag: 'Aesthetic Movement',
    era: '2010s-Present',
    quote: 'Transform your physique, transform your life.',
    signatureMoves: [
      'Heavy Deadlift',
      'Overhead Press',
      'Incline DB Press',
      'Weighted Dips',
    ],
    sampleWorkout: [
      (name: 'Deadlift', sets: 3, reps: '3-5', muscle: 'Back'),
      (name: 'Overhead Press', sets: 4, reps: '6-8', muscle: 'Shoulders'),
      (name: 'Incline Dumbbell Press', sets: 4, reps: '8-10', muscle: 'Chest'),
      (name: 'Dips', sets: 3, reps: '8-12', muscle: 'Chest'),
      (name: 'Pull-Ups', sets: 4, reps: '8-12', muscle: 'Back'),
    ],
  ),
  LegendProfile(
    id: 'jeff',
    name: 'Jeff Seid',
    category: 'Modern Influencer',
    achievement: 'Youngest IFBB Pro',
    titleTag: 'Aesthetic Phenom',
    era: '2010s-Present',
    quote: "Don't count the days — make the days count.",
    signatureMoves: [
      'Incline Flyes',
      'Side Lateral Raises',
      'EZ Bar Curls',
      'Skull Crushers',
    ],
    sampleWorkout: [
      (name: 'Incline Dumbbell Press', sets: 4, reps: '8-12', muscle: 'Chest'),
      (name: 'Lateral Raises', sets: 4, reps: '12-15', muscle: 'Shoulders'),
      (name: 'Barbell Curl', sets: 4, reps: '10-12', muscle: 'Arms'),
      (name: 'Skull Crushers', sets: 4, reps: '10-12', muscle: 'Arms'),
      (name: 'Hanging Leg Raises', sets: 4, reps: '15-20', muscle: 'Abs'),
    ],
  ),
  LegendProfile(
    id: 'sam',
    name: 'Sam Sulek',
    category: 'Modern Influencer',
    achievement: 'Raw Heavy Lifting Icon',
    titleTag: 'Daily Grind Phenom',
    era: '2020s-Present',
    quote: 'Progress is built one rep at a time.',
    signatureMoves: [
      'Heavy Incline Press',
      'Cable Tricep Pushdowns',
      'Single-Arm Lat Pulldown',
    ],
    sampleWorkout: [
      (name: 'Incline Dumbbell Press', sets: 4, reps: '6-10', muscle: 'Chest'),
      (name: 'Cable Crossover', sets: 4, reps: '10-15', muscle: 'Chest'),
      (name: 'Lat Pulldown', sets: 4, reps: '8-12', muscle: 'Back'),
      (name: 'Tricep Pushdown', sets: 4, reps: '10-15', muscle: 'Arms'),
      (name: 'Dumbbell Curl', sets: 4, reps: '10-12', muscle: 'Arms'),
    ],
  ),
];
