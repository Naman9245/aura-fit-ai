<p align="center">
  <img src="docs/pictures/banner.webp" width="880" alt="AURA FIT AI. Log Indian food in seconds, train anywhere, and keep your streak with Josh and Jeet. Round Josh and slim Jeet, both bright blue, share a high five.">
</p>

[![app tests](https://github.com/Naman9245/aura-fit-ai/actions/workflows/app-tests.yml/badge.svg)](https://github.com/Naman9245/aura-fit-ai/actions/workflows/app-tests.yml)

AURA FIT AI is a fitness app for Indians who cook at home, eat at a mess or a dhaba, and train at a gym or at home. It logs a day of Indian meals in under a minute, sets daily targets that are personal and safe, and builds a weekly workout plan for a gym, dumbbells or no equipment. Two characters keep you at it: Josh until day 60 of your streak, and Jeet from there on.

It's an Android app in Flutter on Supabase ([why](docs/adr/001-flutter-and-supabase.md)). Everything works offline on the phone; an account backs it up and syncs it. The first Play Store release is planned for May 2027.

<p align="center">
  <picture>
    <source media="(max-width: 640px) and (prefers-reduced-motion: reduce)" srcset="docs/pictures/opening-still.webp" width="48%">
    <source media="(prefers-reduced-motion: reduce)" srcset="docs/pictures/opening-still.webp">
    <source media="(max-width: 640px)" srcset="docs/pictures/opening.webp" width="48%">
    <img src="docs/pictures/opening.webp" width="24%" alt="The opening. Josh runs on a treadmill, Jeet leans on the wrong button, the speed jumps from 6 to 20, and Josh flies into the glass: SMACK! Then he says hello.">
  </picture>
  <picture>
    <source media="(max-width: 640px) and (prefers-reduced-motion: reduce)" srcset="docs/pictures/log-a-meal-still.webp" width="48%">
    <source media="(prefers-reduced-motion: reduce)" srcset="docs/pictures/log-a-meal-still.webp">
    <source media="(max-width: 640px)" srcset="docs/pictures/log-a-meal.webp" width="48%">
    <img src="docs/pictures/log-a-meal.webp" width="24%" alt="Five taps log a roti and a bowl of dal for lunch. The calories left count down from 898 to 630, and Josh hops along the bar and catches his bite.">
  </picture>
  <picture>
    <source media="(max-width: 640px) and (prefers-reduced-motion: reduce)" srcset="docs/pictures/streak-day-still.webp" width="48%">
    <source media="(prefers-reduced-motion: reduce)" srcset="docs/pictures/streak-day-still.webp">
    <source media="(max-width: 640px)" srcset="docs/pictures/streak-day.webp" width="48%">
    <img src="docs/pictures/streak-day.webp" width="24%" alt="On Progress, only today's weight is missing. Once it is saved, the streak goes from 9 to 10 and Josh hops on along the road.">
  </picture>
  <picture>
    <source media="(max-width: 640px) and (prefers-reduced-motion: reduce)" srcset="docs/pictures/day-60-still.webp" width="48%">
    <source media="(prefers-reduced-motion: reduce)" srcset="docs/pictures/day-60-still.webp">
    <source media="(max-width: 640px)" srcset="docs/pictures/day-60.webp" width="48%">
    <img src="docs/pictures/day-60.webp" width="24%" alt="Day 60. Josh comes in with sunglasses and a suitcase, high-fives Jeet and leaves on his break. Jeet pulls the app down: now it is his.">
  </picture>
</p>

Every picture here is drawn by the app's own code, with made-up data ([how](app/README.md#the-readmes-pictures)).

**Where it stands (25 December 2026):** version 0.3.5. The PRD's P0 launch scope and the "Your trainer" milestone are built, and the whole app has a new look with Josh and Jeet drawn live in 3D. All of the app's tests pass, and the live Supabase project is up to date. Next is getting it to testers: see [What's left](#whats-left).

## Contents

- [Josh and Jeet](#josh-and-jeet)
- [Features](#features)
- [Architecture](#architecture)
- [Repository layout](#repository-layout)
- [Run, test and build](#run-test-and-build)
- [Rules for changing things](#rules-for-changing-things)
- [What's left](#whats-left)

## Josh and Jeet

<p align="center">
  <img src="docs/pictures/josh.webp" width="880" alt="Josh, until day 60. Round and cheerful, with you from the very first day. He waves hello, curls a dumbbell in a white headband, dances when you finish, and goes on his break with sunglasses and a suitcase.">
</p>
<p align="center">
  <img src="docs/pictures/jeet.webp" width="880" alt="Jeet, from day 60 on. Slim and springy, in a white headband. Keep a 60-day streak and he stays. He takes over with his hands on his hips, curls a dumbbell, dances when you finish, and naps on rest days.">
</p>

They're part of nearly every page. Josh walks along your calories as you log, and eats what you add. He looks over the edge of a sheet while you fill it in, shuts his eyes for your weight, lifts along in your workouts, and naps on rest days. What he says fits your day.

Reach a 60-day streak and Josh goes on his break. From then on the app is Jeet's: his face, his tall letters, and a new road to day 365. He stays, even if a streak ends later.

<p align="center">
  <picture>
    <source media="(max-width: 640px)" srcset="docs/pictures/jeets-app-tall.webp">
    <img src="docs/pictures/jeets-app.webp" width="880" alt="Today on day 72: Jeet stands on the calorie bar, and the titles are in his tall letters. Train with Jeet: Upper Body B in his tall letters, and Jeet curling a dumbbell. Progress on day 72. Josh is on a break, and a new road goes from day 75 to day 365. Workout done, in letters as wide as the screen, with Jeet dancing under them.">
  </picture>
</p>

How they're made is under [How it looks and feels](#how-it-looks-and-feels).

## Features

### Getting started

<p align="center">
  <picture>
    <source media="(max-width: 640px)" srcset="docs/pictures/getting-started-tall.webp">
    <img src="docs/pictures/getting-started.webp" width="880" alt="Hi, I'm Josh, in huge blue letters, with Josh standing below them. The height and weight question. Josh holds the edge of the page with his eyes shut and says: I'm not looking! Your plan: 1,200 kcal a day, raised to the safe minimum, with protein, carbs, fat, water and steps. Jeet waves over the question How long a streak? with 5, 10, 21, 30 and 60 days to pick from.">
  </picture>
</p>

- **The opening**, once, for someone new. It goes one tap at a time: each scene plays, then waits for a tap anywhere on the screen, and nobody stands frozen meanwhile.
  - Josh runs on a treadmill, talking in a cloud, with his speed in huge numbers behind him. Jeet bounces in, backs him up, says hello, and leans on the machine. It jumps from 6 to 20 and stays there, Josh flat out, until the tap that sends him tumbling into the glass: SMACK, cracks and stars.
  - He peels off, says hello, and jumps up behind the edge of the page. He looks over it while you answer **six questions**: his eyes follow your finger, he cheers a different way for each answer, and he shuts his eyes for your weight. What you pick turns solid blue, and numbers have their own keys.
  - He drops back down beside **your plan**. Then Jeet runs in and pushes him off the screen, asks how long a streak you're going for, jumps up, grabs the app and hauls it down like a shutter.
  - Someone who had the app before Josh and Jeet gets it once after the update, without the questions.
  - It can be skipped at any point, and watched again from the account sheet.
- **Every other start.** The dot on Android's launch screen jumps, lands as Josh (or Jeet, after day 60), and he pulls the app down: about three seconds on the day's first open, with the app's name, and under two after that.
  - The app is built above the screen meanwhile, so it adds no wait. On a slow frame it slows down for a moment rather than skipping part of itself.
  - A tap skips it, the home-screen widget's buttons skip it, and it doesn't play when the phone removes animations.
- **The questions.** Goal (lose fat, gain muscle, both, stay the same, train for a sport), birth date, sex, height (cm or feet and inches) and weight, activity level and diet. Diet can be skipped, "I'd rather not say" is an answer, and going back keeps everything.
- **Daily targets.** Calories, protein, carbs, fat, water and steps. **How we calculated this** shows the working step by step, with the sources (Mifflin–St Jeor; ICMR-NIN).
  - Calories never go below the safe minimum: 1,200 kcal for women, 1,500 kcal for men.
  - Formula v2 uses adjusted weight above BMI 30, and caps deficits by maintenance.
  - Each goal keeps the formula version it was made with, so old targets never change underneath you.
- **Weekend flex**, a switch on the Targets page, off until you want it. Up to 100 kcal come off each day from Monday to Friday, and Sunday gets all of it, so the week adds up to the same.
  - No day goes below the safe minimum: near it less comes off, and with no room at all the switch says why.
  - Turned on in the middle of a week, that Sunday gets only what the days since then gave up. Protein and fat stay the same; only carbs move.
  - It counts from the day you turn it on or off. Past days keep the targets they had, on Progress too.
- **An account is optional.** The app works fully without one: everything stays on the phone. Signing in (Google, or email with a 6-digit code) backs everything up and syncs it across phones. Only typing a meal for AI to read needs an account.

### Today

<p align="center">
  <picture>
    <source media="(max-width: 640px)" srcset="docs/pictures/today-tall.webp">
    <img src="docs/pictures/today.webp" width="880" alt="Today: 739 kcal left in huge numbers. Josh stands on the bar and says: 2,600 steps to go! Today's goals as five rings, and cards for water, steps, protein and weight. Three everyday dinners that fit the 739 kcal left, each with its calories and a plus button. The water sheet, with Josh looking over it: six sizes from a 150 ml cup to a one-litre bottle.">
  </picture>
</p>

- **The calories left**, as big as they fit, with Josh walking along the bar under them as you log:
  - What he says fits the day: the next goal to go for, a workout waiting, a meal that may be missing.
  - What you log flies to his mouth, and he eats it.
  - When a day needs a second look, like well over target or very low in the evening, a calm note says so kindly. Nothing turns red.
- **Today's goals:**
  - The goals: calories on target, protein, water, steps, and the day's workout. Rest days count as done.
  - Rings fill as each goal gets closer, then turn into ticks.
  - Calories only count as done near the target and never below the safe minimum, so eating too little is never a goal met.
- **Water** fills its card like a glass, with **+250 ml** in one tap and a sheet of sizes. **Protein** counts down and lights up once it's all in. **Steps** and **weight** go on wheels, so no keyboard is needed.
- **Your 7-day average**, calories and protein.
- **Next meal.** Three everyday meals for the next meal not logged yet, like "Roti & soya chunks: 3 rotis · soya chunks · salad, 520 kcal, 28 g protein":
  - They fit that meal's share of the calories and protein left, and never go over what's left.
  - Matched to your diet; protein-rich ones first; foods you often have come higher, and ones already eaten today lower.
  - Tap one to see what's in it, and log the whole meal in one go, with Undo.
- **Home-screen widget** (Android): calories and protein left today, with **+ 250 ml** and **+ Log food**. The buttons open the app, which does the logging. Within half an hour after midnight it goes on to the new day's calories by itself, without the app being opened.
- **Yesterday / Today** switch, shared with the Food tab.

### Food

<p align="center">
  <picture>
    <source media="(max-width: 640px)" srcset="docs/pictures/food-tall.webp">
    <img src="docs/pictures/food.webp" width="880" alt="Food: What did you eat? with a box to type in, a microphone and a Read it button. Josh says: I'm all ears! Check your lunch: roti and dal matched to the food list, and a special curry marked as an AI estimate to check. The meal logger before a search: breads and rice with a plus button each, and rows for lentils, vegetables and more. Jeera aloo: 158 kcal, by the small bowl, the mini bowl or the plate, with a wheel for how many and three choices for the oil. Egg, one page for all of them: boiled, omelette, curry, bhurji or fried, and how many. An omelette: plain or masala, what it was cooked in and how many teaspoons, with whites, cheese and more a tap away, and the calories as you go. A search for jeera aloo, just added, and a bar that says 1 added to lunch. Eaten today: 722 kcal, with breakfast, lunch and snack, each to save or add to.">
  </picture>
</p>

- **Pick the meal.** Breakfast, lunch, snack or dinner; it defaults by the time of day.
- **"What did you eat?"**
  - Type it in English or Hinglish, or tap the mic and say it. The phone's own speech app listens, so AURA has no microphone permission and gets only the words. The first tap says so before anything listens.
  - AI reads it, and the food list supplies the numbers wherever a dish matches.
  - You check and adjust everything before it's saved.
  - Offline, or past the daily limit, it falls back calmly to search and quick add.
- **Search 875 Indian foods**, offline and in under 50 ms:
  - What's in the list: the everyday sabzis, dals, breads, rice, dosas, curries, snacks, sweets and drinks, worked out from their recipes with what was assumed shown on each; raw staples and fruit from USDA; and packaged staples from labels.
  - The dish people mean comes first: "dal" is toor dal, "bhindi" the cooked one before the raw one.
  - Spelling-tolerant: "parantha", "gobhi", "daal", "panner", "chaval" and "makke di roti" all work.
  - Typo-tolerant: "chiken curry" and "panir tika" work, and so do "panipuri" and "2 bowls of dal".
- **Portions the way people eat:**
  - small bowl (a katori), bowl, plate or grams;
  - rotis, parathas, puris, naans and other breads by the bread, in a small, medium or large size;
  - samosas, kachoris, gulab jamuns and other snacks and sweets by their own name;
  - egg curry by the egg (+ gravy);
  - chicken, mutton and fish curries by a small, medium or large piece with gravy;
  - tandoori chicken by the leg piece, drumstick or wing.
  - Amounts read naturally: "2 medium parathas", "2 eggs + gravy".
- **A whole plate in one go.** The logger stays open while you add: a bar at the bottom shows "3 added to lunch · 520 kcal" with **Done**, and one Undo takes back the lot.
  - **+** on every food adds it in one tap, as you last had it ("3 small rotis, low oil"); tapping the food opens its portions, starting there too.
  - Before you type: the foods you have most often at that meal, and **Build a plate**, row by row (bread and rice, lentils and beans, vegetables, yogurt and salad, protein), matched to your diet.
- **Oil and ghee in one tap.** Low, home style or extra, on dishes cooked in it. Tea, sweets and fruit don't ask.
- **One Egg.** Type "egg", "anda" or "omelette" and there's one card, not a row for two eggs and another for three.
  - Inside, pick how it was made (boiled, omelette, curry, bhurji or fried) and how many eggs. Then only what that needs: plain or masala, and the oil, butter or ghee, for an omelette; nothing more for a boiled egg.
  - Egg whites, and cheese or vegetables in an omelette, are one tap further. With nothing added, it's a plain omelette: just egg and salt.
  - It starts from the last egg you had. Egg biryani, egg rolls and the like stay dishes of their own.
- **Chicken and paneer: one card each.**
  - Type "chicken" or "paneer" and you get one card, not a long list. Inside are all the ways it comes, under headings ("Plain & grilled", "Curries", "Dry, fried & Indo-Chinese"), each with **+**.
  - A search that names a dish ("chicken 65", "kadai paneer") shows it straight after the card.
  - The plate's protein row opens with the cards your diet eats.
- **Build it yourself**, from what went in. The numbers come from the raw foods, and each builder starts from the last one you made.
  - **Chicken:** breast or thigh by weight, weighed raw or cooked (chicken loses about a quarter in the pan).
  - **Paneer:** regular or low-fat, by weight.
- **Saved meals** (your usual plate in one tap), **quick add** (just the calories, from a label), and **recent dishes again in one tap**.
- **The day's meals.** Edit or delete any entry with one-tap **Undo**, repeat yesterday's meal, or save a meal as a favourite.

### Train

<p align="center">
  <picture>
    <source media="(max-width: 640px)" srcset="docs/pictures/train-tall.webp">
    <img src="docs/pictures/train.webp" width="880" alt="Train: Upper Body B, six exercises in about 40 minutes, with the week above it and Josh lifting. A workout, one exercise at a time: the first set is ticked, a 1:30 rest is running, and Josh lifts along. Seated dumbbell shoulder press in three short steps, with Josh saying: Here's how! Workout done, in huge letters, with Josh dancing. Your training: gym or home, how long you have trained, and three to six days a week. Editing Upper Body B: drag to reorder, change the sets, swap or remove an exercise. The exercise picker, with a search, muscle groups and a switch for only what you have. Rest day, with Josh asleep on his feet.">
  </picture>
</p>

- **Your plan.** Choose where you train (a gym, dumbbells at home, or no equipment), how long you've trained, and 3–6 days a week. **Sunday is always rest.** Change it any time, for when you start or stop going to the gym.

  | Days | Week |
  |---|---|
  | 3 | Full body A, B, C on Monday, Wednesday, Friday |
  | 4 | Upper A, Lower A, Upper B, Lower B |
  | 5 | Push, Pull, Legs, Upper, Lower |
  | 6 | Push, Pull, Legs, twice, Monday to Saturday |

  - Plans come from rules on the phone, never AI.
  - Each move (squat, hinge, push, pull…) picks the exercise for the place, and an easier variation for people new to training.
  - Big lifts get more sets and 90 s rest.
- **Your own routine.** "Edit workout" changes any workout of the plan: add exercises, swap one for another of the same muscle, remove, drag to reorder, and change the sets. The change applies on every day with that workout (both leg days in a 6-day week), syncs to your other phones, and "Josh's plan" puts it back. A new setup starts from Josh's plan again.
- **115 standard exercises**, each with two or three how-to cues, found by search, muscle (chest, back, shoulders, arms, legs and glutes, core, cardio) and what you have:
  - Home: squats, lunges, push-ups (knee, wide, decline, diamond), pike push-ups, doorframe rows, dips, planks, crunches, leg raises, burpees, skipping, a brisk walk.
  - Dumbbells: goblet and sumo squats, deadlifts, RDLs, hip thrusts, step-ups, bench press, flyes, rows, shrugs, Arnold press, raises, curls, kickbacks, farmer's carry.
  - Gym: squat, deadlift, hack squat, leg press, hip thrust, bench and incline bench, pec deck, cable crossover, overhead press, rows, pulldowns, pull-ups and chin-ups, dips, curls, cable work and machines, treadmill and bike.
- **Week strip.** Each day's workout, rest or active rest, with done days ticked.
- **Workout screen**, one exercise at a time, with Josh lifting along:
  - Every set with reps (or seconds) and kilos, filled in from last time.
  - When every planned set was done to the top of the range, it offers the next weight up (double progression), or keeps the one you had.
  - A rest timer after each set that keeps time with the app closed, and what's up next.
  - Every set is kept on the phone as it's ticked. If Android closes the app in the middle, Today and Train offer to carry on, save it as it is, or drop it.
  - Finishing saves it, with confetti. Leaving part-way asks whether to save.
- **Step counter.** "Count my steps" uses Google Play services' step recording, which keeps counting with the app closed, and the phone's own step sensor as a backup; whichever counted more wins. Steps refresh when the app opens and every 5 minutes while it's open. A number you typed stays, and the phone adds what you walk after it. Steps you remove stay removed, until you tap "Use my phone's count". With two phones in one account, a walk both counted counts once: of counts that ran at the same time the higher one stands, and only ones after each other add up.

### Progress

<p align="center">
  <picture>
    <source media="(max-width: 640px)" srcset="docs/pictures/progress-tall.webp">
    <img src="docs/pictures/progress.webp" width="880" alt="A 12-day streak: Josh on the road to day 60, Jeet waiting at the end, and today's weight still to log. November with every counted day in blue, days in a row joined into bars, and the weight trend under it. Tuesday, 24 November: water, steps and weight are all logged, and how each goal went. The weigh-in wheel at 63.9 kg, with Josh's eyes shut.">
  </picture>
</p>

- **The streak** is days in a row. A day counts once **water, steps and weight** are all logged; food doesn't have to be. Miss a day and it starts again from 0, and your best one is kept. Today never breaks it: until it counts, the streak is what yesterday left.
- **The road to day 60.**
  - Josh stands on the road at the streak's day, with marks at 5, 10, 21, 30 and 60. Hold him and drag him along it, and it says when you'd get there.
  - Under him is what today still needs. Tap it to log it, and he runs on to the new day when the last one is in.
  - Jeet waits at the end, half see-through. On day 60 Josh comes in with sunglasses and a suitcase, they high-five, and he's off on his break. The app turns into Jeet's: his face, his tall letters, and a new road to day 365. He stays, even if a streak ends later.
- **Calendar.** Days that count are blue, and days in a row are joined into one bar, over the ends of weeks and months too. Tap any day to see which of the three it had, and how it went over that day's goals.
- **Weight trend.** The last 12 weeks, with the 7-day average line, in plain words ("2.1 kg down since 10 September").

### Account and privacy

<p align="center">
  <picture>
    <source media="(max-width: 640px)" srcset="docs/pictures/account-tall.webp">
    <img src="docs/pictures/account.webp" width="880" alt="The account sheet without an account: sign in, my details, export and restore. My details: goal, weight, height, birth date, activity and diet on one page, with an export button. How we calculated this, step by step, from energy at rest to the safe minimum. Save your plan: sign in with Google or an email, after agreeing to what the account keeps.">
  </picture>
</p>

- **My details.** Edit the profile and goal on one screen. Targets update; old goals stay with their formula.
- **Export my data.** All of it, as JSON and CSV, built on the phone, offline, through the share sheet. The phone's own copies of those files go after an hour, and at sign-out.
- **If the diary won't open,** the app says so instead of staying on its launch screen, and offers to try again or save a copy. Nothing is deleted, and an upgrade that stops halfway leaves the diary as it was.
- **Restore from a backup.** Pick the exported JSON with the phone's own file picker (no storage permission). It only adds: nothing on the phone is replaced, restoring the same file twice adds nothing, and what would clash (a second weigh-in on a day, a second active goal, steps counted twice) is left out. Afterwards it says what became of everything: added, already here, removed here before, clashing, damaged, or made by a newer version of the app. If the phone runs out of space halfway, nothing is added at all.
- **Only on this phone.** Someone who never signed in gets the Account button too, with a dot once more than 20 logs are kept only on the phone, and a sheet that offers sign-in, export and restore.
- **Delete account.** Deletes the account and everything in it, on the server and the phone. If the server's answer gets lost, the app says it doesn't know yet, sends nothing more, and keeps asking until it does. Then it clears the phone, or says the account is still there.
- **What the account won't take.** An entry the server refuses is listed on the account sheet with the reason, and can be edited, tried again or removed. A dot on the Account button points to it.
- **No made-up zeros.** While the diary is being read, or when it can't be, Today, Train, Food and Progress say so instead of showing 0. Numbers read earlier stay, with their time.
- **Crash reports** carry where the app broke and the phone model, never meals or the email address, and can be switched off in the account sheet. They need Firebase set up, as described in [What's left](#whats-left).
- **Legal pages.** Privacy and terms are linked from the app, and the app says it isn't medical advice.
- **Nothing goes unsaid.** The consent box, the deletion warning and the privacy policy name everything that goes to the account, and a test fails when something new is sent and they don't. [What leaves the phone](docs/data-map.md) lists all of it, with the answers for Play's Data safety form.

### How it looks and feels

- **Josh and Jeet are drawn live**, not played back from pictures. One small program on the phone's graphics chip (`app/shaders/buddy.glsl`) draws each of them as a single soft shape: body, arms, legs, face and shade.
  - Their bodies were measured from models built in Blender. Everything they do is springs and jumps worked out on the phone, so they squash, stretch, overshoot and settle, and no two moves look the same.
  - Their hands reach real things: the edge they hold, the bar they pull, each other.
  - They watch your finger, blink, glance about, and nod off on rest days.
  - They're as sharp as the phone can draw without dropping a frame: the app times one of them as it starts, and keeps watching. They draw half as often when they're only breathing, and rest after a minute with no touch. If a phone can't draw them, the app works without them.
- **The look:**
  - White, with pale ice cards. Electric blue is for what you tap, what you've picked, page titles and the numbers that matter.
  - Josh's letters are wide, and Jeet's (and every number) are tall, both cut from Anybody. Reading text is Anek Latin. All of it is bundled.
  - Every text colour passes WCAG AA contrast.
- **Motion:** fast and bouncy, and it always gets out of the way.
  - The blue tab pill slides between tabs, and you can drag it. Rings, bars and numbers count up, and buttons give under your finger.
  - Haptics on logs, knocks and tab changes.
  - With "remove animations" on, everything is shown where it settles.
- **Large text.** Every screen is checked at 1.3× text size.

## Architecture

```
 Phone (Flutter, Android)                              Supabase (Mumbai)
┌───────────────────────────────────────┐      ┌───────────────────────────────────┐
│ features/   screens and widgets       │      │ Auth     Google, email + code     │
│     │  Riverpod providers             │      │                                   │
│ data/       repositories              │      │ Postgres + row-level security     │
│     │                                 │      │   profiles, goals, weight_logs,   │
│ Drift (SQLite, schema v9)             │ sync │   meal_entries, saved_meals,      │
│   every table the account has,        │◀────▶│   saved_meal_items,               │
│   plus the food catalogue             │ seq  │   health_samples, workout_sessions│
│                                       │      │   foods (shared, read-only)       │
│ services/   rules in plain Dart:      │      │   ai_usage, ai_calls,             │
│   targets, goals, coach, workouts,    │      │   ai_daily_totals (server only)   │
│   food search, export                 │      │                                   │
│                                       │ HTTPS│ Edge Functions (Deno)             │
│ Android (Kotlin): share sheet,        │─────▶│   parse-meal  ──▶ Gemini 3.5      │
│   Play services steps + sensor        │ +JWT │   delete-account   Flash-Lite     │
└───────────────────────────────────────┘      └───────────────────────────────────┘
```

### On the phone

- **Offline first.** Screens read and write the phone's own database (Drift on SQLite) and never wait for the network.
  - The database runs in write-ahead mode (WAL, synchronous NORMAL): syncing never blocks reading, and a sudden power cut can't corrupt it.
  - A test with a year of heavy logging (5,000+ meals) keeps every Today, Food and Progress query fast.
  - Every row has a UUIDv7 id.
  - Every change marks the row `dirty`.
  - Deletes are soft (`deleted_at`), so they sync too.
- **State and navigation:**
  - Riverpod 3 providers watch the database's streams, so screens update on their own.
  - go_router holds the four tabs in a `StatefulShellRoute`. Each keeps its place, and the logger, the workout screen and the setup screens open over them.
- **Layers:**
  - `features/` holds the screens.
  - `data/` holds the repositories: profile, log, food, workout and account.
  - `buddies/` holds Josh and Jeet: their bodies, springs, moves and scenes, the stages they stand on, and drawing them.
  - `services/` holds the rules as plain, tested Dart: targets, goals, coach lines, workout plans, the step bridge and the export.
  - `widgets/` holds the shared pieces: keys, cards, sheets, wheels, icons and motion.
- **Food search** (`food_search.dart`) runs in memory over the bundled catalogue. A dish's own name counts for more than its other names, and a cooked dish for more than a raw one; words are compared with their Hinglish spelling folded (`foldSpelling`), and near misses (`editDistance`) are tried only when nothing fits. Each food's names are worked out once, and a list of which words are in which foods keeps every key quick.
- **Native Android.**
  - `MainActivity.kt` shares export files through a `FileProvider`, and `Exports.kt` clears them.
  - `StepCounter.kt` reads `TYPE_STEP_COUNTER` and keeps timed readings, every 15 minutes through WorkManager and whenever the app asks. A day's steps are how much the count grew within the day.

### Sync

- **Each table syncs on its own.** It pushes its `dirty` rows, then pulls everything newer than its cursor. The server stamps every write with a sequence number (`seq`, through the `sync_stamp` trigger).
- **The newer write wins.** On the phone, stamp-forward triggers make sure a later edit there always moves its stamp ahead.
- **Unique rows.** The active goal, and one weigh-in per day, keep only one live row: the loser of a clash is retired, not lost.
- **The food catalogue** syncs the same way, by `seq`. The phone starts from the copy bundled in the app (`app/assets/foods.json`) and fetches only foods changed or added after it.

### On the server

The folder has [its own README](supabase/README.md), with the checks and the settings.

- **Row-level security** on every table of a person's data. Each has three policies (read, add and change your own rows, when signed in and not anonymous) and the sync trigger. `supabase/tests/security_test.sql` checks all of it.
- **AI.**
  - The app sends the typed meal to `parse-meal` with the user's sign-in token. The function calls Gemini 3.5 Flash-Lite, with the key held as a server secret.
  - Per-user and app-wide daily limits are enforced in the database, and a call that fails upstream is refunded.
  - Only counts and outcomes are logged, never the meal text.
  - The app matches the result against the verified food list before showing it.
- **`delete-account`** removes the user. Their rows go with them through `on delete cascade`.

### The food catalogue

- **The generator.** `app/tool/build_food_catalogue.py` writes `app/assets/foods.json` from these lists, each row with the `seq` the server gave it:
  - the original seed;
  - `LATER_FIXES`, changes to foods already there;
  - `ADDED_FOODS`, new foods;
  - `dish_recipes.py`, dishes written as what goes in, in grams, and what the cooked dish weighs. Their numbers are worked out from `dish_ingredients.py`, never typed in, and the script checks each one.
- **The server's copy** comes from migrations. CI applies every migration to Postgres and checks the server's catalogue matches `foods.json` row for row (`supabase/tests/check_catalogue.py`).

### CI (GitHub Actions)

- **Flutter app:** `dart format`, `flutter analyze --fatal-infos`, and all tests (unit, database, migration and widget).
- **Edge Functions:** Deno tests.
- **Supabase:** every migration applied to plain Postgres, then the security, sync and catalogue checks.
- **Website** (`frontend/`): a Next.js static export to GitHub Pages, with the privacy, terms and account deletion pages Play needs.

## Repository layout

```
app/                         the Flutter app (more in app/README.md)
├── lib/
│   ├── core/                theme, router, links, error reporting, formatting
│   ├── buddies/             Josh and Jeet: bodies, springs, moves, scenes
│   ├── data/                Drift tables, repositories, sync engine
│   ├── features/            opening (every start), story (the first one, the
│   │                        questions and day 60), targets, account, shell
│   │                        (tabs), today, food, nutrition (logger), train,
│   │                        progress
│   ├── services/            targets, goals, coach rules, workouts, steps, export
│   ├── widgets/             keys, cards, sheets, wheels, icons, motion
│   └── models/options.dart  every fixed choice, stored as the server allows
├── android/                 MainActivity.kt, StepCounter.kt, signing, R8 rules
├── assets/                  foods.json, fonts and their licences, the light
│                            on Josh and Jeet, the treadmill
├── shaders/                 the program that draws Josh and Jeet, in a version
│                            for each, and for what they carry
├── test/                    unit, database, migration and widget tests
└── tool/                    food catalogue generator, screenshots, the
                             opening's frames, these pictures, icon, fonts
supabase/                    the server (more in supabase/README.md)
├── migrations/              the schema and catalogue, one SQL file per change
├── functions/               parse-meal, delete-account, shared Gemini adapter
└── tests/                   security, sync and catalogue checks, Postgres shim
frontend/                    the website: landing, privacy, terms, account deletion
docs/                        the PRD, decision records, what leaves the phone,
                             and the README's pictures
design/                      the app's first mascot, a panda made in Blender
```

## Run, test and build

The app finds its server through `app/env/supabase.json`, which stays out of git. Copy `app/env/supabase.example.json` there and fill in the project's URL, its publishable key and Google's web client ID. All three are public by design, and row-level security guards everything behind them. A build without the file runs, but can't sign in, and says so.

```bash
cd app
flutter pub get
flutter run --dart-define-from-file=env/supabase.json    # a phone or an emulator
flutter test                                             # every test, no network
cd android && ./gradlew :app:testDebugUnitTest           # the Android side's own tests
flutter test tool/screenshots_test.dart                  # every screen to build/screenshots/
flutter test tool/story_frames_test.dart                 # the opening, frame by frame, to build/story/
python tool/readme_pictures.py                           # every picture in this README, to docs/pictures/
```

To install on a phone, or send to a tester, build an APK, signed with this computer's own test key:

```bash
flutter build apk --release --split-per-abi -P testKey=true --dart-define-from-file=env/supabase.json
# build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

To release on Google Play, follow `app/README.md`: an upload key, an app bundle, and Play's signing SHA-1 for Google sign-in.

The database checks run in CI. On a Supabase project, paste `supabase/tests/security_test.sql`, then `supabase/tests/sync_test.sql`, into the SQL editor; each rolls itself back.

## Rules for changing things

- **Never edit an applied migration.** Supabase won't run it again, so the phone and the server would drift apart. Add a new migration instead.
- **After applying a migration to the live project,** rename its file to the version Supabase recorded.
- **To change or add a food:**
  1. Add a migration that updates or inserts it, letting `foods_seq` number it.
  2. Add the change to `LATER_FIXES` with that number. For new dishes, write a list of recipes like `dish_recipes.py`.
  3. Run the generator. CI then checks the two match.
- **To change the phone's schema:**
  1. Bump `schemaVersion`.
  2. Add a migration step.
  3. Run `dart run drift_dev make-migrations`, and add the matching SQL migration.
- **After adding a native Android library,** check the release build on a real phone. R8 shrinking can strip what tests never touch: WorkManager's database needed `proguard-rules.pro`.
- **When something new is sent off the phone,** say so in the same pull request: the privacy policy, the consent box, the deletion warning and `docs/data-map.md`. `app/test/core/privacy_words_test.dart` fails until the account's tables are in all of them.
- **Process:** one branch and one pull request per piece of work, so CI checks it before it lands. No secrets in git: `env/supabase.json`, `key.properties`, the keystore and `google-services.json` are all ignored.

## What's left

### To share with testers (setup only you can do)

- [ ] **Google Play.** A Play Console account ($25, once) and an upload key.
  - A bundle for Play won't build without the upload key. APKs for testers use this computer's test key, asked for with `-P testKey=true`.
  - Testers who install today's APK will need to reinstall once the upload key is used.
  - Internal testing then gives testers a Play link with automatic updates.
- [ ] **Google sign-in from Play.** After the first upload, add Play's app-signing SHA-1 as an Android OAuth client, or Google sign-in fails silently on Play installs.
- [ ] **Email sign-in at scale.** Supabase's built-in email sends only a few messages an hour. Set up custom SMTP with a domain, and the Site URL.
- [ ] **The website on GitHub Pages.** Switch Pages on and set the `CONTACT_EMAIL` repository variable. Play needs the privacy and deletion pages live, and until then the app's own links to them open a page that isn't there.
- [ ] **Crash reports.** Add `google-services.json` from a Firebase project.
- [ ] **Gemini's paid service.** The key is on the free one for now, where Google may use the words of a meal to improve its products. The privacy policy and the consent box say so. [What leaves the phone](docs/data-map.md) has what to change once billing is on.
- [ ] **Supabase.** Move the project to Pro, in its own organisation, before real users: daily backups, and no pausing.

**Sharing today, before Play:**
1. Send `app-arm64-v8a-release.apk` as a document on WhatsApp.
2. The tester allows "Install unknown apps" and taps "Install anyway".
3. For each new version, build it on the same computer and send it again.

### Left from the "Your trainer" milestone

- [ ] **Cook it yourself.** Your own dish from its ingredients ("makes 3 katori"), saved for logging again. It needs `my_dishes` and `my_dish_ingredients` tables.
- [ ] **Food for training.** What to eat before and after a workout, on Today, matched to your diet.
- [ ] **Sunday check-in.** The week in review: weight trend, workouts done, goals hit, with Josh.
- [ ] **Exercises:** pictures or a body map; workout history and personal bests; moving a workout to another day.
- [ ] **Safety:**
  - A pain or injury question that leaves out exercises and suggests a physiotherapist.
  - One review of the plans by a certified strength coach.

### PRD P1 (about three months after launch)

- [ ] N6: meal photo scan, checked against a 100-meal weighed Indian benchmark.
- [ ] N10: an anonymous count of searches that found nothing, to grow the food list.
- [x] D5: an Android home-screen widget.
- [ ] D7: a weekly calorie budget, borrowable across days. Weekend flex is the first part of it: weekdays that give Sunday a little more.
- [ ] C1–C2: an AI coach chat, released only after a 50-prompt safety check.
- [ ] R1: meal and water reminders, with quiet hours.

### PRD P2

- [ ] N7: barcode scanning.
- [ ] D6: a shareable Sunday summary card.
- [x] C3: "What should I eat next?" with three options.
- [ ] C4: an adaptive weekly calorie target after 14 days.
- [ ] Health Connect sync (and HealthKit on iOS).
- [ ] Hindi UI.
- [ ] The iOS release.

### Known gaps

- **The website** still has the look, the photos and the food count from before Josh and Jeet.
- **Phone steps** only count from the moment the permission is given, so the first day is partial.
- **The server goes first** when a synced table gets a column: apply the migration before any build that sends it, or that table stops syncing (`20261225194516_steps_started_at` is the latest).
- **Older builds** can't read steps marked as counted by the phone. Every phone signed in to an account should run the latest build.
- **Formula v2's numbers** (the BMI 30 blend, the deficit caps, the fat minimum) are built as the PRD proposed and still need confirming.
- **`FoodRepository`** reads `assets/foods.json` from the working directory before the app bundle. That's test plumbing in production code; tests should pass the loader instead.
- **No real-phone accessibility pass yet.** Screen-reader labels are tested in widget tests; a full TalkBack pass on a phone is still to do.
- **The PRD PDF** (`docs/AURA-FIT-AI-PRD.pdf`) is in a public repository. That's fine if it's meant to be public.
