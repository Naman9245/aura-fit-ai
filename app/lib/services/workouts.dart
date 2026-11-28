import 'dart:convert';

import 'package:aurafit/models/options.dart';
import 'package:flutter/foundation.dart';

// Workout plans worked out on the phone from simple, well-known rules
// (PRD T1-T3), never by AI: where you train (gym, dumbbells or home), how
// many days a week (3 to 6, Sunday always rest) and how long you've been
// training. Every exercise is a standard one, with a few plain cues. People
// can change any workout of their plan into their own (Routine).

/// The part of the body an exercise is mainly for, to find it by.
enum Muscle {
  chest('Chest'),
  back('Back'),
  shoulders('Shoulders'),
  arms('Arms'),
  legs('Legs & glutes'),
  core('Core'),
  cardio('Cardio');

  const Muscle(this.label);

  final String label;
}

/// What an exercise needs.
enum Kit {
  body('No equipment'),
  dumbbells('Dumbbells'),
  gym('Gym');

  const Kit(this.label);

  final String label;

  /// Whether someone training at [place] has it.
  bool fits(TrainingPlace place) => switch (this) {
    Kit.body => true,
    Kit.dumbbells => place != TrainingPlace.home,
    Kit.gym => place == TrainingPlace.gym,
  };
}

/// One exercise, with how to do it.
@immutable
class Exercise {
  const Exercise(
    this.id,
    this.name,
    this.muscles,
    this.cues, {
    required this.group,
    this.kit = Kit.body,
    this.big = false,
    this.reps = (8, 12),
    this.seconds,
    this.weighted = false,
    this.eachSide = false,
    this.kgStep = 1,
  });

  final String id;
  final String name;

  /// What it works, for the screen: "Chest, shoulders, triceps".
  final String muscles;

  /// Two or three short how-to lines.
  final List<String> cues;

  /// The part of the body it's mainly for.
  final Muscle group;

  /// What it needs.
  final Kit kit;

  /// A big lift, working several joints at once, that needs a longer rest.
  final bool big;

  /// The rep range to aim for, when it's counted in reps.
  final (int, int) reps;

  /// Held or done for this many seconds instead, like a plank or a walk.
  final int? seconds;

  /// Done with a weight, so its kilos are logged.
  final bool weighted;

  /// Reps or seconds are for each leg, arm or side.
  final bool eachSide;

  /// How much the weight goes up or down by: 2.5 kg on a barbell.
  final double kgStep;
}

Exercise _bw(
  String id,
  String name,
  String muscles,
  List<String> cues, {
  required Muscle group,
  Kit kit = Kit.body,
  bool big = false,
  (int, int) reps = (8, 12),
  int? seconds,
  bool eachSide = false,
}) => Exercise(
  id,
  name,
  muscles,
  cues,
  group: group,
  kit: kit,
  big: big,
  reps: reps,
  seconds: seconds,
  eachSide: eachSide,
);

Exercise _kg(
  String id,
  String name,
  String muscles,
  List<String> cues, {
  required Muscle group,
  required Kit kit,
  bool big = false,
  (int, int) reps = (8, 12),
  int? seconds,
  bool eachSide = false,
  double kgStep = 1,
}) => Exercise(
  id,
  name,
  muscles,
  cues,
  group: group,
  kit: kit,
  big: big,
  reps: reps,
  seconds: seconds,
  weighted: true,
  eachSide: eachSide,
  kgStep: kgStep,
);

/// Every exercise, by id: the ones the plans use, and more to add.
final Map<String, Exercise> exerciseLibrary = {
  for (final e in <Exercise>[
    // At home, no equipment.
    _bw(
      'chair_squat',
      'Chair Squat',
      'Legs, glutes',
      [
        'Stand in front of a chair, feet shoulder-width apart',
        'Sit back until you just touch the chair, chest up',
        'Push through your heels to stand',
      ],
      reps: (10, 15),
      group: Muscle.legs,
      big: true,
    ),
    _bw(
      'bw_squat',
      'Bodyweight Squat',
      'Legs, glutes',
      [
        'Feet shoulder-width apart, toes slightly out',
        'Sit back and down until thighs are level, chest up',
        'Push the floor away to stand',
      ],
      reps: (12, 20),
      group: Muscle.legs,
      big: true,
    ),
    _bw(
      'reverse_lunge',
      'Reverse Lunge',
      'Legs, glutes',
      [
        'Step one foot back and lower until both knees bend to 90°',
        'Front knee stays over the ankle',
        'Push through the front heel to come back',
      ],
      eachSide: true,
      group: Muscle.legs,
      big: true,
    ),
    _bw(
      'split_squat',
      'Bulgarian Split Squat',
      'Legs, glutes',
      [
        'Back foot on a chair or bed, front foot a stride ahead',
        'Lower straight down, torso tall',
        'Drive up through the front heel',
      ],
      eachSide: true,
      group: Muscle.legs,
      big: true,
    ),
    _bw(
      'glute_bridge',
      'Glute Bridge',
      'Glutes, hamstrings',
      [
        'Lie on your back, knees bent, feet flat',
        'Squeeze your glutes and lift your hips in a straight line',
        'Pause at the top, lower slowly',
      ],
      reps: (12, 20),
      group: Muscle.legs,
    ),
    _bw(
      'single_leg_bridge',
      'Single-Leg Glute Bridge',
      'Glutes, hamstrings',
      [
        'Like a glute bridge, with one leg straight in the air',
        'Lift through the heel on the floor',
        'Keep the hips level',
      ],
      eachSide: true,
      group: Muscle.legs,
    ),
    _bw(
      'incline_pushup',
      'Incline Push-up',
      'Chest, shoulders, triceps',
      [
        'Hands on a bed, table or wall, a little wider than shoulders',
        'Body in one straight line, lower your chest to the edge',
        'Push back up without letting the hips sag',
      ],
      reps: (8, 15),
      group: Muscle.chest,
      big: true,
    ),
    _bw(
      'pushup',
      'Push-up',
      'Chest, shoulders, triceps',
      [
        'Hands under the shoulders, body in one straight line',
        'Lower until your chest is a fist from the floor',
        'Push up; on your knees if the last reps get hard',
      ],
      reps: (6, 15),
      group: Muscle.chest,
      big: true,
    ),
    _bw(
      'pike_pushup',
      'Pike Push-up',
      'Shoulders, triceps',
      [
        'Hips high in an upside-down V, hands shoulder-width',
        'Bend the elbows to bring your head towards the floor',
        'Push back up',
      ],
      reps: (5, 10),
      group: Muscle.shoulders,
      big: true,
    ),
    _bw(
      'superman',
      'Superman',
      'Lower back, glutes',
      [
        'Lie face down, arms forward',
        'Lift arms, chest and legs a little off the floor',
        'Hold for two seconds, lower slowly',
      ],
      reps: (10, 15),
      group: Muscle.back,
    ),
    _bw(
      'reverse_snow_angel',
      'Reverse Snow Angel',
      'Upper back, shoulders',
      [
        'Lie face down, arms by your sides, lifted off the floor',
        'Sweep the arms overhead in a wide arc, and back',
        'Keep them off the floor the whole time',
      ],
      reps: (8, 12),
      group: Muscle.back,
    ),
    _bw(
      'door_row',
      'Doorframe Row',
      'Back, biceps',
      [
        'Hold both sides of a sturdy doorframe, toes near the frame',
        'Lean back with straight arms, body in one line',
        'Pull your chest to the frame, then lower slowly',
      ],
      reps: (8, 15),
      group: Muscle.back,
      big: true,
    ),
    _bw(
      'towel_curl',
      'Towel Curl',
      'Biceps',
      [
        'Stand on the middle of a towel, an end in each hand',
        'Curl the ends up while the foot holds the towel down',
        'Make it harder by pressing down harder with the foot',
      ],
      reps: (10, 15),
      group: Muscle.arms,
    ),
    _bw(
      'chair_dip',
      'Chair Dip',
      'Triceps, chest',
      [
        'Hands on the edge of a steady chair behind you',
        'Bend the elbows to lower, shoulders away from the ears',
        'Push back up; bend the knees to make it easier',
      ],
      reps: (8, 15),
      group: Muscle.arms,
    ),
    _bw(
      'plank',
      'Plank',
      'Core',
      [
        'Elbows under shoulders, body in one straight line',
        'Squeeze the glutes and brace the stomach',
        'Breathe steadily',
      ],
      seconds: 30,
      group: Muscle.core,
    ),
    _bw(
      'side_plank',
      'Side Plank',
      'Core, obliques',
      [
        'On one elbow, feet stacked, hips lifted',
        'Body in one straight line',
        'On the knees to make it easier',
      ],
      seconds: 20,
      eachSide: true,
      group: Muscle.core,
    ),
    _bw(
      'dead_bug',
      'Dead Bug',
      'Core',
      [
        'On your back, arms up, knees bent over the hips',
        'Lower the opposite arm and leg slowly, back pressed down',
        'Return, then the other side',
      ],
      eachSide: true,
      group: Muscle.core,
    ),
    _bw(
      'mountain_climber',
      'Mountain Climbers',
      'Core, cardio',
      [
        'Push-up position, hands under shoulders',
        'Drive the knees in turn towards the chest',
        'Keep the hips low and steady',
      ],
      seconds: 30,
      group: Muscle.cardio,
    ),
    _bw(
      'calf_raise',
      'Calf Raise',
      'Calves',
      [
        'Balls of the feet on a step, hold something for balance',
        'Rise as high as you can',
        'Lower the heels below the step, slowly',
      ],
      reps: (15, 25),
      group: Muscle.legs,
    ),
    _bw(
      'wall_sit',
      'Wall Sit',
      'Legs',
      [
        'Back flat on a wall, slide down until knees are at 90°',
        'Feet flat, knees over ankles',
        'Hold and breathe',
      ],
      seconds: 30,
      group: Muscle.legs,
    ),

    // With dumbbells.
    _kg(
      'goblet_squat',
      'Goblet Squat',
      'Legs, glutes',
      [
        'Hold one dumbbell at the chest, elbows down',
        'Sit down between the heels, chest up',
        'Drive up through the whole foot',
      ],
      group: Muscle.legs,
      kit: Kit.dumbbells,
      big: true,
    ),
    _kg(
      'db_rdl',
      'Dumbbell Romanian Deadlift',
      'Hamstrings, glutes',
      [
        'Dumbbells in front of the thighs, knees soft',
        'Push the hips back, sliding the weights down the legs',
        'Stop when you feel the hamstrings stretch, then stand tall',
      ],
      group: Muscle.legs,
      kit: Kit.dumbbells,
      big: true,
    ),
    _kg(
      'db_split_squat',
      'Dumbbell Split Squat',
      'Legs, glutes',
      [
        'A dumbbell in each hand, one foot a stride ahead',
        'Lower straight down until the back knee nearly touches',
        'Drive up through the front heel',
      ],
      eachSide: true,
      group: Muscle.legs,
      kit: Kit.dumbbells,
      big: true,
    ),
    _kg(
      'db_floor_press',
      'Dumbbell Floor Press',
      'Chest, triceps',
      [
        'Lie on the floor or a bench, dumbbells over the chest',
        'Lower until the upper arms touch the floor',
        'Press back up, wrists straight',
      ],
      group: Muscle.chest,
      kit: Kit.dumbbells,
      big: true,
    ),
    _kg(
      'db_ohp',
      'Dumbbell Shoulder Press',
      'Shoulders, triceps',
      [
        'Dumbbells at shoulder height, palms forward',
        'Press overhead without arching the back',
        'Lower with control',
      ],
      group: Muscle.shoulders,
      kit: Kit.dumbbells,
      big: true,
    ),
    _kg(
      'db_row',
      'One-Arm Dumbbell Row',
      'Back, biceps',
      [
        'One hand and knee on a bench or chair, back flat',
        'Pull the dumbbell to the hip',
        'Lower it all the way, slowly',
      ],
      eachSide: true,
      group: Muscle.back,
      kit: Kit.dumbbells,
      big: true,
    ),
    _kg(
      'db_pullover',
      'Dumbbell Pullover',
      'Back, chest',
      [
        'Lie on a bench or floor, one dumbbell held over the chest',
        'Lower it behind the head with arms slightly bent',
        'Pull it back over the chest',
      ],
      reps: (10, 12),
      group: Muscle.back,
      kit: Kit.dumbbells,
    ),
    _kg(
      'db_curl',
      'Dumbbell Curl',
      'Biceps',
      [
        'Elbows at your sides',
        'Curl the weights up, palms facing up',
        'Lower slowly, no swinging',
      ],
      reps: (10, 15),
      group: Muscle.arms,
      kit: Kit.dumbbells,
    ),
    _kg(
      'db_hammer_curl',
      'Hammer Curl',
      'Biceps, forearms',
      [
        'Palms facing each other',
        'Curl up keeping the elbows still',
        'Lower slowly',
      ],
      reps: (10, 15),
      group: Muscle.arms,
      kit: Kit.dumbbells,
    ),
    _kg(
      'db_oh_extension',
      'Overhead Triceps Extension',
      'Triceps',
      [
        'Hold one dumbbell overhead with both hands',
        'Lower it behind the head, elbows pointing up',
        'Straighten the arms',
      ],
      reps: (10, 15),
      group: Muscle.arms,
      kit: Kit.dumbbells,
    ),
    _kg(
      'db_lateral_raise',
      'Lateral Raise',
      'Shoulders',
      [
        'Dumbbells at the sides, elbows slightly bent',
        'Raise them out to shoulder height',
        'Lower slowly; light weights are enough',
      ],
      reps: (12, 15),
      group: Muscle.shoulders,
      kit: Kit.dumbbells,
    ),
    _kg(
      'db_reverse_fly',
      'Bent-Over Reverse Fly',
      'Upper back, rear shoulders',
      [
        'Hinge forward with a flat back, dumbbells hanging',
        'Raise them out to the sides, squeezing the shoulder blades',
        'Lower slowly',
      ],
      reps: (12, 15),
      group: Muscle.shoulders,
      kit: Kit.dumbbells,
    ),
    _kg(
      'db_calf_raise',
      'Dumbbell Calf Raise',
      'Calves',
      [
        'A dumbbell in each hand, balls of the feet on a step',
        'Rise high, pause',
        'Lower the heels below the step',
      ],
      reps: (12, 20),
      group: Muscle.legs,
      kit: Kit.dumbbells,
    ),

    // At the gym.
    _kg(
      'leg_press',
      'Leg Press',
      'Legs, glutes',
      [
        'Feet shoulder-width on the plate',
        'Lower until the knees are at about 90°',
        'Press up without locking the knees',
      ],
      reps: (10, 12),
      kgStep: 5,
      group: Muscle.legs,
      kit: Kit.gym,
      big: true,
    ),
    _kg(
      'back_squat',
      'Barbell Back Squat',
      'Legs, glutes, core',
      [
        'Bar on the upper back, feet shoulder-width',
        'Brace, then sit down until thighs are level',
        'Drive up, knees in line with the toes',
      ],
      reps: (6, 10),
      kgStep: 2.5,
      group: Muscle.legs,
      kit: Kit.gym,
      big: true,
    ),
    _kg(
      'rdl',
      'Barbell Romanian Deadlift',
      'Hamstrings, glutes, back',
      [
        'Bar at the hips, knees soft, back flat',
        'Push the hips back, bar close to the legs',
        'Stand tall by squeezing the glutes',
      ],
      reps: (8, 10),
      kgStep: 2.5,
      group: Muscle.legs,
      kit: Kit.gym,
      big: true,
    ),
    _kg(
      'walking_lunge',
      'Walking Lunge',
      'Legs, glutes',
      [
        'A dumbbell in each hand',
        'Step forward and lower the back knee towards the floor',
        'Drive up and step through',
      ],
      reps: (10, 12),
      eachSide: true,
      group: Muscle.legs,
      kit: Kit.dumbbells,
      big: true,
    ),
    _kg(
      'machine_chest_press',
      'Machine Chest Press',
      'Chest, triceps',
      [
        'Handles at mid-chest, back against the pad',
        'Press out until the arms are nearly straight',
        'Return slowly',
      ],
      reps: (10, 12),
      kgStep: 2.5,
      group: Muscle.chest,
      kit: Kit.gym,
      big: true,
    ),
    _kg(
      'bench_press',
      'Barbell Bench Press',
      'Chest, shoulders, triceps',
      [
        'Eyes under the bar, feet flat, shoulder blades squeezed',
        'Lower the bar to the middle of the chest',
        'Press up; use a spotter or safety pins',
      ],
      reps: (6, 10),
      kgStep: 2.5,
      group: Muscle.chest,
      kit: Kit.gym,
      big: true,
    ),
    _kg(
      'incline_db_press',
      'Incline Dumbbell Press',
      'Upper chest, shoulders',
      [
        'Bench at about 30°, dumbbells at the chest',
        'Press up and slightly in',
        'Lower with control',
      ],
      group: Muscle.chest,
      kit: Kit.gym,
      big: true,
    ),
    _kg(
      'seated_db_press',
      'Seated Dumbbell Shoulder Press',
      'Shoulders, triceps',
      [
        'Back against an upright bench',
        'Press the dumbbells overhead',
        'Lower to shoulder height',
      ],
      group: Muscle.shoulders,
      kit: Kit.gym,
      big: true,
    ),
    _kg(
      'lat_pulldown',
      'Lat Pulldown',
      'Back, biceps',
      [
        'Grip a little wider than shoulders, thighs under the pad',
        'Pull the bar to the upper chest, chest up',
        'Let it rise slowly',
      ],
      reps: (8, 12),
      kgStep: 2.5,
      group: Muscle.back,
      kit: Kit.gym,
      big: true,
    ),
    _bw(
      'pull_up',
      'Pull-up',
      'Back, biceps',
      [
        'Hang with hands shoulder-width, palms away',
        'Pull until the chin clears the bar',
        'Use the assisted machine or a band if needed',
      ],
      reps: (5, 10),
      group: Muscle.back,
      kit: Kit.gym,
      big: true,
    ),
    _kg(
      'cable_row',
      'Seated Cable Row',
      'Back, biceps',
      [
        'Sit tall, feet on the platform, knees soft',
        'Pull the handle to the stomach, shoulder blades together',
        'Let the arms straighten slowly',
      ],
      reps: (8, 12),
      kgStep: 2.5,
      group: Muscle.back,
      kit: Kit.gym,
      big: true,
    ),
    _kg(
      'ez_curl',
      'EZ-Bar Curl',
      'Biceps',
      [
        'Hold the angled grips, elbows at your sides',
        'Curl up without swinging',
        'Lower slowly',
      ],
      reps: (10, 12),
      kgStep: 2.5,
      group: Muscle.arms,
      kit: Kit.gym,
    ),
    _kg(
      'triceps_pushdown',
      'Cable Triceps Pushdown',
      'Triceps',
      [
        'Elbows pinned to your sides',
        'Push the bar or rope down until the arms are straight',
        'Let it come up to about chest height',
      ],
      reps: (10, 15),
      kgStep: 2.5,
      group: Muscle.arms,
      kit: Kit.gym,
    ),
    _kg(
      'face_pull',
      'Face Pull',
      'Rear shoulders, upper back',
      [
        'Rope at face height',
        'Pull towards the eyes, elbows high and wide',
        'Squeeze, then return slowly',
      ],
      reps: (12, 15),
      kgStep: 2.5,
      group: Muscle.shoulders,
      kit: Kit.gym,
    ),
    _kg(
      'leg_curl',
      'Leg Curl',
      'Hamstrings',
      [
        'Pad just above the heels',
        'Curl the heels towards you',
        'Lower slowly',
      ],
      reps: (10, 15),
      kgStep: 2.5,
      group: Muscle.legs,
      kit: Kit.gym,
    ),
    _kg(
      'leg_extension',
      'Leg Extension',
      'Quads',
      [
        'Pad on the front of the ankles',
        'Straighten the legs, pause',
        'Lower slowly',
      ],
      reps: (10, 15),
      kgStep: 2.5,
      group: Muscle.legs,
      kit: Kit.gym,
    ),
    _kg(
      'calf_machine',
      'Standing Calf Raise',
      'Calves',
      [
        'Shoulders under the pads, balls of the feet on the edge',
        'Rise high, pause',
        'Lower the heels fully',
      ],
      reps: (10, 15),
      kgStep: 2.5,
      group: Muscle.legs,
      kit: Kit.gym,
    ),
    _kg(
      'cable_crunch',
      'Cable Crunch',
      'Core',
      [
        'Kneel facing the cable, rope by your head',
        'Curl down, ribs towards hips',
        'Return slowly',
      ],
      reps: (10, 15),
      kgStep: 2.5,
      group: Muscle.core,
      kit: Kit.gym,
    ),

    // More at home, no equipment.
    _bw(
      'knee_pushup',
      'Knee Push-up',
      'Chest, shoulders, triceps',
      [
        'Hands under your shoulders, knees on the floor',
        'Keep a straight line from your knees to your head',
        'Lower your chest to the floor, then push back up',
      ],
      reps: (8, 15),
      group: Muscle.chest,
    ),
    _bw(
      'wide_pushup',
      'Wide Push-up',
      'Chest, shoulders',
      [
        'Hands a little wider than your shoulders',
        'Body in one straight line, core tight',
        'Lower until your chest nearly touches, then push up',
      ],
      reps: (8, 15),
      group: Muscle.chest,
      big: true,
    ),
    _bw(
      'decline_pushup',
      'Decline Push-up',
      'Upper chest, shoulders',
      [
        'Feet up on a bed or step, hands on the floor',
        'Keep your hips in line; don\'t let them sag',
        'Lower your chest, then push the floor away',
      ],
      reps: (6, 12),
      group: Muscle.chest,
      big: true,
    ),
    _bw(
      'diamond_pushup',
      'Diamond Push-up',
      'Triceps, chest',
      [
        'Hands together under your chest, thumbs and fingers touching',
        'Elbows stay close to your sides',
        'Lower slowly, then press back up',
      ],
      reps: (6, 12),
      group: Muscle.arms,
    ),
    _bw(
      'jump_squat',
      'Jump Squat',
      'Legs, glutes',
      [
        'Squat down with your chest up',
        'Jump up hard',
        'Land softly and go straight into the next squat',
      ],
      reps: (10, 15),
      group: Muscle.legs,
    ),
    _bw(
      'sumo_squat',
      'Sumo Squat',
      'Legs, inner thighs, glutes',
      [
        'Feet wide, toes turned out',
        'Sit straight down, knees pushing out over your toes',
        'Squeeze your glutes to stand',
      ],
      reps: (12, 20),
      group: Muscle.legs,
    ),
    _bw(
      'step_up',
      'Step-up',
      'Legs, glutes',
      [
        'A sturdy step or stair, not a chair that can slide',
        'Drive through the heel on the step to stand up on it',
        'Step down slowly, then do the other leg',
      ],
      reps: (10, 12),
      eachSide: true,
      group: Muscle.legs,
    ),
    _bw(
      'side_lunge',
      'Side Lunge',
      'Legs, inner thighs, glutes',
      [
        'Step wide to one side and sit back into that hip',
        'Keep the other leg straight, both feet flat',
        'Push back to the middle',
      ],
      reps: (8, 12),
      eachSide: true,
      group: Muscle.legs,
    ),
    _bw(
      'donkey_kick',
      'Donkey Kick',
      'Glutes',
      [
        'On hands and knees, back flat',
        'Kick one foot up towards the ceiling, knee bent',
        'Squeeze at the top, lower slowly',
      ],
      reps: (12, 15),
      eachSide: true,
      group: Muscle.legs,
    ),
    _bw(
      'crunch',
      'Crunch',
      'Abs',
      [
        'Lie on your back, knees bent, hands by your ears',
        'Curl your shoulders off the floor with your abs',
        'Lower slowly, and don\'t pull on your neck',
      ],
      reps: (12, 20),
      group: Muscle.core,
    ),
    _bw(
      'bicycle_crunch',
      'Bicycle Crunch',
      'Abs, obliques',
      [
        'Lie on your back, hands by your ears, legs up',
        'Bring one elbow towards the other knee as the other leg straightens',
        'Switch sides slowly, with control',
      ],
      reps: (10, 15),
      eachSide: true,
      group: Muscle.core,
    ),
    _bw(
      'leg_raise',
      'Lying Leg Raise',
      'Lower abs',
      [
        'Lie flat, hands under your hips',
        'Raise your straight legs up towards the ceiling',
        'Lower slowly, without your back arching',
      ],
      reps: (8, 15),
      group: Muscle.core,
    ),
    _bw(
      'russian_twist',
      'Russian Twist',
      'Obliques',
      [
        'Sit leaning back a little, knees bent, feet down',
        'Turn your chest and hands to one side, then the other',
        'Keep your back straight; lift your feet to make it harder',
      ],
      reps: (10, 15),
      eachSide: true,
      group: Muscle.core,
    ),
    _bw(
      'flutter_kicks',
      'Flutter Kicks',
      'Lower abs',
      [
        'Lie flat, hands under your hips, legs just off the floor',
        'Kick your legs up and down in small, quick moves',
        'Keep your lower back pressed down',
      ],
      seconds: 30,
      group: Muscle.core,
    ),
    _bw(
      'bird_dog',
      'Bird Dog',
      'Core, lower back',
      [
        'On hands and knees, back flat',
        'Reach one arm forward and the other leg back',
        'Hold for a second, come back, switch sides',
      ],
      reps: (8, 12),
      eachSide: true,
      group: Muscle.core,
    ),
    _bw(
      'hollow_hold',
      'Hollow Hold',
      'Core',
      [
        'Lie on your back, arms overhead',
        'Lift your shoulders and legs, lower back pressed down',
        'Bend your knees to make it easier',
      ],
      seconds: 20,
      group: Muscle.core,
    ),
    _bw(
      'burpee',
      'Burpee',
      'Full body',
      [
        'Squat down and put your hands on the floor',
        'Jump your feet back to a push-up position, then back in',
        'Stand and jump with your arms overhead',
      ],
      reps: (8, 12),
      group: Muscle.cardio,
    ),
    _bw(
      'jumping_jack',
      'Jumping Jacks',
      'Full body',
      [
        'Jump your feet out wide as your arms go overhead',
        'Jump back together as your arms come down',
        'Stay light on your toes',
      ],
      seconds: 40,
      group: Muscle.cardio,
    ),
    _bw(
      'high_knees',
      'High Knees',
      'Legs, heart',
      [
        'Run on the spot',
        'Bring each knee up to hip height',
        'Pump your arms and stay on the balls of your feet',
      ],
      seconds: 30,
      group: Muscle.cardio,
    ),
    _bw(
      'skater_jump',
      'Skater Jumps',
      'Legs, glutes',
      [
        'Leap sideways from one foot to the other',
        'Land softly on one leg, the other sweeping behind',
        'Keep your chest up and knees soft',
      ],
      reps: (10, 16),
      eachSide: true,
      group: Muscle.cardio,
    ),
    _bw(
      'skipping',
      'Skipping',
      'Calves, heart',
      [
        'Jump just high enough to clear the rope',
        'Turn the rope with your wrists, elbows close',
        'No rope? Do the same small jumps without one',
      ],
      seconds: 60,
      group: Muscle.cardio,
    ),
    _bw(
      'brisk_walk',
      'Brisk Walk',
      'Heart, legs',
      [
        'Walk fast enough that talking takes some effort',
        'Stand tall and swing your arms',
        'Outside, on a terrace, or on a treadmill',
      ],
      seconds: 1200,
      group: Muscle.cardio,
    ),

    // More with dumbbells.
    _kg(
      'db_bench_press',
      'Dumbbell Bench Press',
      'Chest, shoulders, triceps',
      [
        'Lie on a bench, dumbbells over your chest',
        'Lower them to the sides of your chest, elbows at 45°',
        'Press up until your arms are straight',
      ],
      group: Muscle.chest,
      kit: Kit.dumbbells,
      big: true,
    ),
    _kg(
      'db_fly',
      'Dumbbell Fly',
      'Chest',
      [
        'Lie on a bench or the floor, dumbbells over your chest, palms facing',
        'Open your arms wide, elbows slightly bent',
        'Bring them back up the same way',
      ],
      reps: (10, 15),
      group: Muscle.chest,
      kit: Kit.dumbbells,
    ),
    _kg(
      'db_shrug',
      'Dumbbell Shrug',
      'Traps',
      [
        'Stand tall, dumbbells at your sides',
        'Lift your shoulders straight up towards your ears',
        'Pause, then lower slowly; don\'t roll them',
      ],
      reps: (10, 15),
      group: Muscle.back,
      kit: Kit.dumbbells,
    ),
    _kg(
      'db_front_raise',
      'Front Raise',
      'Front shoulders',
      [
        'Stand tall, dumbbells in front of your thighs',
        'Raise them straight ahead to shoulder height',
        'Lower slowly, with no swinging',
      ],
      reps: (10, 12),
      group: Muscle.shoulders,
      kit: Kit.dumbbells,
    ),
    _kg(
      'arnold_press',
      'Arnold Press',
      'Shoulders, triceps',
      [
        'Dumbbells at chin height, palms facing you',
        'Press up, turning your palms forward as you go',
        'Turn them back as you lower',
      ],
      group: Muscle.shoulders,
      kit: Kit.dumbbells,
      big: true,
    ),
    _kg(
      'concentration_curl',
      'Concentration Curl',
      'Biceps',
      [
        'Sit with your elbow against the inside of your thigh',
        'Curl the dumbbell up to your shoulder',
        'Lower all the way, slowly',
      ],
      reps: (10, 12),
      eachSide: true,
      group: Muscle.arms,
      kit: Kit.dumbbells,
    ),
    _kg(
      'db_kickback',
      'Triceps Kickback',
      'Triceps',
      [
        'Lean forward with a flat back, upper arm along your side',
        'Straighten your elbow to push the dumbbell back',
        'Only your forearm moves',
      ],
      reps: (10, 15),
      eachSide: true,
      group: Muscle.arms,
      kit: Kit.dumbbells,
    ),
    _kg(
      'db_skull_crusher',
      'Dumbbell Skull Crusher',
      'Triceps',
      [
        'Lie on a bench or the floor, dumbbells straight up',
        'Bend only your elbows to lower them beside your head',
        'Straighten your arms back up',
      ],
      reps: (10, 12),
      group: Muscle.arms,
      kit: Kit.dumbbells,
    ),
    _kg(
      'db_sumo_squat',
      'Dumbbell Sumo Squat',
      'Legs, inner thighs, glutes',
      [
        'Feet wide, toes out, one dumbbell held between your legs',
        'Sit straight down, knees out over your toes',
        'Stand by squeezing your glutes',
      ],
      reps: (10, 15),
      group: Muscle.legs,
      kit: Kit.dumbbells,
      big: true,
    ),
    _kg(
      'db_step_up',
      'Dumbbell Step-up',
      'Legs, glutes',
      [
        'A dumbbell in each hand, a sturdy step in front of you',
        'Step up and drive through that heel to stand',
        'Step down with control',
      ],
      eachSide: true,
      group: Muscle.legs,
      kit: Kit.dumbbells,
      big: true,
    ),
    _kg(
      'db_hip_thrust',
      'Dumbbell Hip Thrust',
      'Glutes, hamstrings',
      [
        'Upper back against a bench or bed, dumbbell on your hips',
        'Push through your heels to lift your hips level',
        'Squeeze at the top, lower slowly',
      ],
      reps: (10, 15),
      group: Muscle.legs,
      kit: Kit.dumbbells,
      big: true,
    ),
    _kg(
      'db_deadlift',
      'Dumbbell Deadlift',
      'Legs, back, glutes',
      [
        'Dumbbells in front of your shins, feet hip-width apart',
        'Hips back and knees bent, back flat',
        'Stand up tall, pushing the floor away',
      ],
      group: Muscle.legs,
      kit: Kit.dumbbells,
      big: true,
    ),
    _kg(
      'db_reverse_lunge',
      'Dumbbell Reverse Lunge',
      'Legs, glutes',
      [
        'A dumbbell in each hand',
        'Step back and lower until both knees bend to 90°',
        'Push through the front heel to come back',
      ],
      eachSide: true,
      group: Muscle.legs,
      kit: Kit.dumbbells,
      big: true,
    ),
    _kg(
      'farmer_carry',
      "Farmer's Carry",
      'Grip, core, traps',
      [
        'A heavy dumbbell in each hand',
        'Walk tall with small steps, shoulders back',
        'Don\'t let the weights swing',
      ],
      seconds: 40,
      group: Muscle.core,
      kit: Kit.dumbbells,
    ),

    // More at the gym.
    _kg(
      'deadlift',
      'Barbell Deadlift',
      'Back, glutes, hamstrings',
      [
        'Bar over your mid-foot, hips back, back flat',
        'Push the floor away and stand up tall',
        'Lower the bar down your legs the same way',
      ],
      reps: (5, 8),
      kgStep: 2.5,
      group: Muscle.legs,
      kit: Kit.gym,
      big: true,
    ),
    _kg(
      'hack_squat',
      'Hack Squat',
      'Quads, glutes',
      [
        'Back flat on the pad, feet shoulder-width apart',
        'Lower until your thighs are level',
        'Push through your whole foot to stand',
      ],
      kgStep: 2.5,
      group: Muscle.legs,
      kit: Kit.gym,
      big: true,
    ),
    _kg(
      'hip_thrust',
      'Barbell Hip Thrust',
      'Glutes, hamstrings',
      [
        'Upper back on a bench, padded bar across your hips',
        'Push through your heels to lift your hips level',
        'Squeeze your glutes, lower slowly',
      ],
      kgStep: 2.5,
      group: Muscle.legs,
      kit: Kit.gym,
      big: true,
    ),
    _kg(
      'seated_calf_raise',
      'Seated Calf Raise',
      'Calves',
      [
        'Knees under the pad, balls of your feet on the edge',
        'Raise your heels as high as you can',
        'Lower until you feel a stretch',
      ],
      reps: (12, 15),
      group: Muscle.legs,
      kit: Kit.gym,
    ),
    _kg(
      'hip_abduction',
      'Hip Abduction Machine',
      'Outer glutes',
      [
        'Sit tall, pads on the outside of your knees',
        'Push your knees out against the pads',
        'Come back slowly; don\'t let the weights bang',
      ],
      reps: (12, 15),
      group: Muscle.legs,
      kit: Kit.gym,
    ),
    _kg(
      'cable_kickback',
      'Cable Glute Kickback',
      'Glutes',
      [
        'Ankle strap on a low cable, hold the frame',
        'Push your leg straight back, squeezing the glute',
        'Return slowly, back flat',
      ],
      reps: (12, 15),
      eachSide: true,
      group: Muscle.legs,
      kit: Kit.gym,
    ),
    _kg(
      'incline_bench',
      'Incline Bench Press',
      'Upper chest, shoulders, triceps',
      [
        'Bench at about 30°, bar over your upper chest',
        'Lower it to just below your collarbone',
        'Press straight up',
      ],
      reps: (6, 10),
      kgStep: 2.5,
      group: Muscle.chest,
      kit: Kit.gym,
      big: true,
    ),
    _kg(
      'pec_deck',
      'Pec Deck',
      'Chest',
      [
        'Sit tall, hands or forearms on the handles',
        'Bring them together in front of your chest',
        'Open slowly until you feel a stretch',
      ],
      reps: (10, 15),
      group: Muscle.chest,
      kit: Kit.gym,
    ),
    _kg(
      'cable_crossover',
      'Cable Crossover',
      'Chest',
      [
        'Stand between the cables, handles at shoulder height, one foot forward',
        'Bring your hands together in front of your chest in an arc',
        'Return slowly, elbows soft',
      ],
      reps: (10, 15),
      group: Muscle.chest,
      kit: Kit.gym,
    ),
    _kg(
      'ohp',
      'Barbell Overhead Press',
      'Shoulders, triceps',
      [
        'Bar at your collarbone, hands just outside your shoulders',
        'Press straight up, moving your head back out of the way',
        'Squeeze your glutes so your back doesn\'t arch',
      ],
      reps: (6, 10),
      kgStep: 2.5,
      group: Muscle.shoulders,
      kit: Kit.gym,
      big: true,
    ),
    _kg(
      'machine_shoulder_press',
      'Machine Shoulder Press',
      'Shoulders, triceps',
      [
        'Seat set so the handles are at shoulder height',
        'Press up until your arms are nearly straight',
        'Lower with control',
      ],
      group: Muscle.shoulders,
      kit: Kit.gym,
      big: true,
    ),
    _kg(
      'cable_lateral_raise',
      'Cable Lateral Raise',
      'Shoulders',
      [
        'Stand side-on to a low cable, handle in the far hand',
        'Raise your arm out to the side, to shoulder height',
        'Lower slowly',
      ],
      reps: (12, 15),
      eachSide: true,
      group: Muscle.shoulders,
      kit: Kit.gym,
    ),
    _kg(
      'reverse_pec_deck',
      'Reverse Pec Deck',
      'Rear shoulders, upper back',
      [
        'Face the pad, handles at shoulder height',
        'Open your arms out wide, squeezing your shoulder blades',
        'Return slowly',
      ],
      reps: (12, 15),
      group: Muscle.shoulders,
      kit: Kit.gym,
    ),
    _kg(
      'barbell_row',
      'Barbell Row',
      'Back, biceps',
      [
        'Lean forward with a flat back, bar hanging below your shoulders',
        'Pull the bar to your lower ribs',
        'Lower it under control',
      ],
      reps: (8, 10),
      kgStep: 2.5,
      group: Muscle.back,
      kit: Kit.gym,
      big: true,
    ),
    _kg(
      't_bar_row',
      'T-Bar Row',
      'Back, biceps',
      [
        'Stand over the bar, chest up, back flat',
        'Pull the handle to your chest',
        'Lower slowly',
      ],
      kgStep: 2.5,
      group: Muscle.back,
      kit: Kit.gym,
      big: true,
    ),
    _kg(
      'straight_arm_pulldown',
      'Straight-Arm Pulldown',
      'Lats',
      [
        'Face a high cable, arms straight, leaning forward a little',
        'Pull the bar down to your thighs with straight arms',
        'Let it rise slowly',
      ],
      reps: (10, 15),
      group: Muscle.back,
      kit: Kit.gym,
    ),
    _bw(
      'assisted_pull_up',
      'Assisted Pull-up',
      'Back, biceps',
      [
        'Kneel on the pad, hands wider than your shoulders',
        'Pull your chest up towards the bar',
        'Lower all the way',
      ],
      reps: (6, 10),
      group: Muscle.back,
      kit: Kit.gym,
      big: true,
    ),
    _bw(
      'chin_up',
      'Chin-up',
      'Back, biceps',
      [
        'Hands shoulder-width apart, palms facing you',
        'Pull until your chin is over the bar',
        'Lower all the way down',
      ],
      reps: (5, 10),
      group: Muscle.back,
      kit: Kit.gym,
      big: true,
    ),
    _kg(
      'barbell_curl',
      'Barbell Curl',
      'Biceps',
      [
        'Stand tall, bar at your thighs, palms forward',
        'Curl it up without swinging your body',
        'Lower slowly',
      ],
      kgStep: 2.5,
      group: Muscle.arms,
      kit: Kit.gym,
    ),
    _kg(
      'preacher_curl',
      'Preacher Curl',
      'Biceps',
      [
        'Upper arms flat on the pad',
        'Curl the weight up',
        'Lower all the way, slowly',
      ],
      reps: (10, 12),
      group: Muscle.arms,
      kit: Kit.gym,
    ),
    _kg(
      'cable_curl',
      'Cable Curl',
      'Biceps',
      [
        'Face a low cable, elbows at your sides',
        'Curl the bar up to your chest',
        'Lower slowly',
      ],
      reps: (10, 15),
      group: Muscle.arms,
      kit: Kit.gym,
    ),
    _kg(
      'overhead_cable_extension',
      'Overhead Cable Extension',
      'Triceps',
      [
        'Face away from the cable, rope behind your head',
        'Straighten your arms overhead',
        'Bend only at the elbows to come back',
      ],
      reps: (10, 15),
      group: Muscle.arms,
      kit: Kit.gym,
    ),
    _kg(
      'skull_crusher',
      'EZ-Bar Skull Crusher',
      'Triceps',
      [
        'Lie on a bench, bar straight up over your chest',
        'Bend your elbows to lower it towards your forehead',
        'Straighten your arms back up',
      ],
      kgStep: 2.5,
      group: Muscle.arms,
      kit: Kit.gym,
    ),
    _kg(
      'close_grip_bench',
      'Close-Grip Bench Press',
      'Triceps, chest',
      [
        'Hands shoulder-width apart on the bar',
        'Lower it to your lower chest, elbows close',
        'Press up',
      ],
      reps: (6, 10),
      kgStep: 2.5,
      group: Muscle.arms,
      kit: Kit.gym,
      big: true,
    ),
    _bw(
      'bar_dip',
      'Dips',
      'Chest, triceps',
      [
        'Hold the bars, arms straight',
        'Lower until your upper arms are level',
        'Push back up; lean forward for more chest',
      ],
      reps: (6, 12),
      group: Muscle.arms,
      kit: Kit.gym,
      big: true,
    ),
    _bw(
      'hanging_knee_raise',
      'Hanging Knee Raise',
      'Abs',
      [
        'Hang from a bar, shoulders pulled down',
        'Bring your knees up towards your chest',
        'Lower slowly, without swinging',
      ],
      reps: (8, 15),
      group: Muscle.core,
      kit: Kit.gym,
    ),
    _bw(
      'treadmill_walk',
      'Incline Treadmill Walk',
      'Heart, legs',
      [
        'Set an incline of 5 to 10%',
        'Walk briskly without holding the rails',
        'Keep a pace where talking is hard but possible',
      ],
      seconds: 900,
      group: Muscle.cardio,
      kit: Kit.gym,
    ),
    _bw(
      'stationary_bike',
      'Stationary Bike',
      'Heart, legs',
      [
        'Seat at hip height, knee a little bent at the bottom',
        'Pedal at a steady, brisk pace',
        'Add resistance to make it harder',
      ],
      seconds: 900,
      group: Muscle.cardio,
      kit: Kit.gym,
    ),
  ])
    e.id: e,
};

/// The kinds of movement a workout is built from.
enum Move {
  squat,
  hinge,
  lunge,
  push,
  overheadPush,
  pull,
  pullDown,
  biceps,
  triceps,
  shoulders,
  rearShoulders,
  hamstrings,
  quads,
  calves,
  core,
  conditioning,
}

/// For each place, the exercise for each move: the easier one for people
/// new to training, then the one for everyone else. A move missing for a
/// place is left out of its workouts.
const Map<TrainingPlace, Map<Move, (String, String)>> _moves = {
  TrainingPlace.home: {
    Move.squat: ('chair_squat', 'bw_squat'),
    Move.hinge: ('glute_bridge', 'single_leg_bridge'),
    Move.lunge: ('reverse_lunge', 'split_squat'),
    Move.push: ('incline_pushup', 'pushup'),
    Move.overheadPush: ('pike_pushup', 'pike_pushup'),
    Move.pull: ('door_row', 'door_row'),
    Move.pullDown: ('reverse_snow_angel', 'reverse_snow_angel'),
    Move.rearShoulders: ('superman', 'superman'),
    Move.biceps: ('towel_curl', 'towel_curl'),
    Move.triceps: ('chair_dip', 'chair_dip'),
    Move.quads: ('wall_sit', 'wall_sit'),
    Move.calves: ('calf_raise', 'calf_raise'),
    Move.core: ('dead_bug', 'plank'),
    Move.conditioning: ('mountain_climber', 'mountain_climber'),
  },
  TrainingPlace.dumbbells: {
    Move.squat: ('goblet_squat', 'goblet_squat'),
    Move.hinge: ('db_rdl', 'db_rdl'),
    Move.lunge: ('reverse_lunge', 'db_split_squat'),
    Move.push: ('db_floor_press', 'db_floor_press'),
    Move.overheadPush: ('db_ohp', 'db_ohp'),
    Move.pull: ('db_row', 'db_row'),
    Move.pullDown: ('db_pullover', 'db_pullover'),
    Move.biceps: ('db_curl', 'db_hammer_curl'),
    Move.triceps: ('db_oh_extension', 'db_oh_extension'),
    Move.shoulders: ('db_lateral_raise', 'db_lateral_raise'),
    Move.rearShoulders: ('db_reverse_fly', 'db_reverse_fly'),
    Move.hamstrings: ('glute_bridge', 'single_leg_bridge'),
    Move.calves: ('db_calf_raise', 'db_calf_raise'),
    Move.core: ('dead_bug', 'plank'),
  },
  TrainingPlace.gym: {
    Move.squat: ('leg_press', 'back_squat'),
    Move.hinge: ('rdl', 'rdl'),
    Move.lunge: ('walking_lunge', 'walking_lunge'),
    Move.push: ('machine_chest_press', 'bench_press'),
    Move.overheadPush: ('seated_db_press', 'seated_db_press'),
    Move.pull: ('cable_row', 'cable_row'),
    Move.pullDown: ('lat_pulldown', 'pull_up'),
    Move.biceps: ('ez_curl', 'ez_curl'),
    Move.triceps: ('triceps_pushdown', 'triceps_pushdown'),
    Move.shoulders: ('db_lateral_raise', 'db_lateral_raise'),
    Move.rearShoulders: ('face_pull', 'face_pull'),
    Move.hamstrings: ('leg_curl', 'leg_curl'),
    Move.quads: ('leg_extension', 'leg_extension'),
    Move.calves: ('calf_machine', 'calf_machine'),
    Move.core: ('plank', 'cable_crunch'),
  },
};

/// The workouts plans are made of: a key, a title and its moves in order.
/// Big moves come first, while you're fresh.
const Map<String, (String, List<Move>)> _templates = {
  'full_a': (
    'FULL BODY A',
    [Move.squat, Move.push, Move.pull, Move.hinge, Move.shoulders, Move.core],
  ),
  'full_b': (
    'FULL BODY B',
    [
      Move.lunge,
      Move.overheadPush,
      Move.pullDown,
      Move.hinge,
      Move.triceps,
      Move.core,
    ],
  ),
  'full_c': (
    'FULL BODY C',
    [
      Move.squat,
      Move.push,
      Move.pull,
      Move.lunge,
      Move.biceps,
      Move.calves,
      Move.conditioning,
    ],
  ),
  'upper_a': (
    'UPPER BODY A',
    [
      Move.push,
      Move.pull,
      Move.overheadPush,
      Move.pullDown,
      Move.biceps,
      Move.triceps,
    ],
  ),
  'upper_b': (
    'UPPER BODY B',
    [
      Move.overheadPush,
      Move.pullDown,
      Move.push,
      Move.pull,
      Move.shoulders,
      Move.rearShoulders,
    ],
  ),
  'lower_a': (
    'LOWER BODY A',
    [Move.squat, Move.hinge, Move.lunge, Move.quads, Move.calves, Move.core],
  ),
  'lower_b': (
    'LOWER BODY B',
    [
      Move.hinge,
      Move.squat,
      Move.lunge,
      Move.hamstrings,
      Move.calves,
      Move.core,
    ],
  ),
  'push': (
    'PUSH DAY',
    [Move.push, Move.overheadPush, Move.shoulders, Move.triceps, Move.core],
  ),
  'pull': (
    'PULL DAY',
    [Move.pullDown, Move.pull, Move.rearShoulders, Move.biceps, Move.core],
  ),
  'legs': (
    'LEG DAY',
    [
      Move.squat,
      Move.hinge,
      Move.lunge,
      Move.hamstrings,
      Move.quads,
      Move.calves,
    ],
  ),
};

/// The moves that work several joints at once: the big lifts.
const _compound = {
  Move.squat,
  Move.hinge,
  Move.lunge,
  Move.push,
  Move.overheadPush,
  Move.pull,
  Move.pullDown,
};

/// Which workout falls on which weekday (1 = Monday), by days a week.
/// Sunday (7) is never in it.
const Map<int, Map<int, String>> _weeks = {
  3: {1: 'full_a', 3: 'full_b', 5: 'full_c'},
  4: {1: 'upper_a', 2: 'lower_a', 4: 'upper_b', 5: 'lower_b'},
  5: {1: 'push', 2: 'pull', 3: 'legs', 4: 'upper_b', 5: 'lower_b'},
  6: {1: 'push', 2: 'pull', 3: 'legs', 4: 'push', 5: 'pull', 6: 'legs'},
};

/// Days a week to start from, by experience.
int suggestedDays(Experience? experience) => switch (experience) {
  Experience.advanced => 5,
  Experience.intermediate => 4,
  _ => 3,
};

/// One exercise in a workout, with what to aim for.
@immutable
class PlannedExercise {
  const PlannedExercise({
    required this.exercise,
    required this.sets,
    required this.restSeconds,
  });

  final Exercise exercise;
  final int sets;
  final int restSeconds;

  /// "3 × 8-12", "3 × 30 s", "3 × 10-12 each side", "1 × 20 min".
  String get target {
    final e = exercise;
    final side = e.eachSide ? ' each side' : '';
    final amount = switch (e.seconds) {
      final s? => formatSeconds(s),
      null => '${e.reps.$1}-${e.reps.$2}',
    };
    return '$sets × $amount$side';
  }
}

/// "45 s", or whole minutes from two minutes up: "20 min".
String formatSeconds(int seconds) =>
    seconds >= 120 && seconds % 60 == 0 ? '${seconds ~/ 60} min' : '$seconds s';

/// A day's workout.
@immutable
class PlannedWorkout {
  const PlannedWorkout({
    required this.key,
    required this.title,
    required this.exercises,
    this.edited = false,
  });

  final String key;
  final String title;
  final List<PlannedExercise> exercises;

  /// Changed by the person from Josh's plan.
  final bool edited;

  int get totalSets => exercises.fold(0, (sum, e) => sum + e.sets);

  /// About how long it takes, with warm-up: each set's work and rest.
  int get minutes {
    var seconds = 5 * 60;
    for (final e in exercises) {
      final work = (e.exercise.seconds ?? 40) * (e.exercise.eachSide ? 2 : 1);
      seconds += e.sets * (work + e.restSeconds);
    }
    return (seconds / 60 / 5).round() * 5;
  }
}

/// What a day of the week holds.
sealed class PlanDay {
  const PlanDay();
}

class TrainingDay extends PlanDay {
  const TrainingDay(this.workout, {required this.number, required this.of});

  final PlannedWorkout workout;

  /// The [number]-th training day of [of] this week.
  final int number;
  final int of;
}

/// Sunday: real rest.
class RestDay extends PlanDay {
  const RestDay();
}

/// Another day off: a walk and a stretch.
class ActiveRestDay extends PlanDay {
  const ActiveRestDay();
}

/// One exercise of a person's own workout, with how many sets.
@immutable
class RoutineExercise {
  const RoutineExercise({required this.id, required this.sets});

  final String id;
  final int sets;

  @override
  bool operator ==(Object other) =>
      other is RoutineExercise && other.id == id && other.sets == sets;

  @override
  int get hashCode => Object.hash(id, sets);
}

/// A person's own changes to their plan: for each workout they changed (by
/// its key, like 'legs'), its exercises in order. It belongs to the plan it
/// was made for ([basis]); with another setup, Josh's plan is back. Kept on
/// the profile as JSON text, so it syncs.
@immutable
class Routine {
  const Routine({required this.basis, required this.workouts});

  final String basis;
  final Map<String, List<RoutineExercise>> workouts;

  /// Reads [text] as saved, or null when there's none or it's broken.
  static Routine? fromJson(String? text) {
    if (text == null || text.isEmpty) return null;
    try {
      final json = jsonDecode(text) as Map<String, Object?>;
      final workouts = json['workouts']! as Map<String, Object?>;
      return Routine(
        basis: json['basis']! as String,
        workouts: {
          for (final MapEntry(:key, :value) in workouts.entries)
            key: [
              for (final item in value! as List<Object?>)
                if (item case {'id': final String id, 'sets': final int sets})
                  RoutineExercise(id: id, sets: sets.clamp(1, 10)),
            ],
        },
      );
    } on Object {
      return null;
    }
  }

  String toJson() => jsonEncode({
    'basis': basis,
    'workouts': {
      for (final MapEntry(:key, :value) in workouts.entries)
        key: [
          for (final item in value) {'id': item.id, 'sets': item.sets},
        ],
    },
  });
}

/// A week of training for a [place], [days] a week and [experience].
@immutable
class TrainingPlan {
  const TrainingPlan({
    required this.place,
    required this.days,
    required this.experience,
    this.routine,
  });

  final TrainingPlace place;
  final int days;
  final Experience? experience;

  /// The person's own changes, used while they're for this plan.
  final Routine? routine;

  bool get _easier => experience == null || experience == Experience.beginner;

  /// Which plan this is, to tell whether a [Routine] was made for it.
  String get basis =>
      '${place.name}-${days.clamp(3, 6)}-${experience?.name ?? 'none'}';

  Map<String, List<RoutineExercise>> get _mine =>
      routine?.basis == basis ? routine!.workouts : const {};

  /// What [weekday] (1 = Monday, 7 = Sunday) holds.
  PlanDay dayOf(int weekday) {
    if (weekday == DateTime.sunday) return const RestDay();
    final week = _weeks[days.clamp(3, 6)]!;
    final key = week[weekday];
    if (key == null) return const ActiveRestDay();
    final order = week.keys.toList()..sort();
    return TrainingDay(
      workout(key),
      number: order.indexOf(weekday) + 1,
      of: order.length,
    );
  }

  /// The weekdays with the workout [key], Monday first.
  List<int> weekdaysOf(String key) => [
    for (final MapEntry(key: weekday, value: k)
        in _weeks[days.clamp(3, 6)]!.entries)
      if (k == key) weekday,
  ]..sort();

  /// Whether the person changed the workout [key].
  bool isEdited(String key) => _mine.containsKey(key);

  /// The workout for a template [key]: the person's own when they changed
  /// it, or Josh's.
  PlannedWorkout workout(String key) {
    final josh = joshWorkout(key);
    final mine = _mine[key];
    if (mine == null) return josh;
    final rests = {
      for (final planned in josh.exercises)
        planned.exercise.id: planned.restSeconds,
    };
    return PlannedWorkout(
      key: key,
      title: josh.title,
      edited: true,
      exercises: [
        for (final item in mine)
          if (exerciseLibrary[item.id] case final exercise?)
            PlannedExercise(
              exercise: exercise,
              sets: item.sets,
              restSeconds:
                  rests[item.id] ??
                  (exercise.big && exercise.seconds == null ? 90 : 60),
            ),
      ],
    );
  }

  /// How many sets an exercise added to a workout starts with, by the same
  /// rule as the plan's. A long walk or ride is done once.
  int setsFor(Exercise exercise) {
    if ((exercise.seconds ?? 0) >= 120) return 1;
    final big = exercise.big && exercise.seconds == null;
    return switch (experience) {
      Experience.advanced => big ? 4 : 3,
      Experience.intermediate => 3,
      _ => big ? 3 : 2,
    };
  }

  /// The routine with the workout [key] set to [exercises], or back to
  /// Josh's with null. Null when nothing is left changed.
  Routine? routineWith(String key, List<RoutineExercise>? exercises) {
    final workouts = {..._mine};
    final josh = [
      for (final planned in joshWorkout(key).exercises)
        RoutineExercise(id: planned.exercise.id, sets: planned.sets),
    ];
    if (exercises == null || listEquals(exercises, josh)) {
      workouts.remove(key);
    } else {
      workouts[key] = List.unmodifiable(exercises);
    }
    return workouts.isEmpty ? null : Routine(basis: basis, workouts: workouts);
  }

  /// Josh's workout for a template [key], with this plan's exercises, sets
  /// and rest.
  PlannedWorkout joshWorkout(String key) {
    final (title, moves) = _templates[key]!;
    final used = <String>{};
    final exercises = <PlannedExercise>[];
    for (final move in moves) {
      final pick = _moves[place]![move];
      if (pick == null) continue;
      final id = _easier ? pick.$1 : pick.$2;
      if (!used.add(id)) continue;
      final exercise = exerciseLibrary[id]!;
      // Big lifts that move several joints get more sets and longer rests.
      final big = _compound.contains(move) && exercise.seconds == null;
      final sets = switch (experience) {
        Experience.advanced => big ? 4 : 3,
        Experience.intermediate => 3,
        _ => big ? 3 : 2,
      };
      exercises.add(
        PlannedExercise(
          exercise: exercise,
          sets: sets,
          restSeconds: big ? 90 : 60,
        ),
      );
    }
    return PlannedWorkout(key: key, title: title, exercises: exercises);
  }
}
