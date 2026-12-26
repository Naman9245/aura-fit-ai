# What leaves the phone

Everything the app sends anywhere: why, where to, what the person can choose, and when it's gone. The [privacy policy](<../frontend/src/app/(marketing)/privacy/page.tsx>), the consent box, the deletion warning and Google Play's Data safety form all have to say the same as this page.

When something new is sent, change them all in the same pull request. For the account's tables, `app/test/core/privacy_words_test.dart` fails until you do.

Last checked against the code on 27 December 2026.

## With an account

Nothing here is sent without one. An account is optional, and nothing is kept in it before they agree in the consent box. Only a forgotten password sends the email address first.

| What | Why | Where | Gone when |
|------|-----|-------|-----------|
| Email, and a password or Google's name, photo link and account ID | To sign in | Supabase Auth, Mumbai | The account is deleted |
| Profile: birth date, sex, height, activity, diet (`profiles`) | To work out the targets | Supabase, Mumbai | The account is deleted |
| Training plan: place, experience, days, own changes (`profiles`) | To plan the workouts | Supabase, Mumbai | The account is deleted |
| Goal and targets, old ones too (`goals`) | To show the targets each day had | Supabase, Mumbai | The account is deleted |
| Weigh-ins (`weight_logs`) | The weight trend and the targets | Supabase, Mumbai | The account is deleted |
| Food (`meal_entries`), and meals saved to log again (`saved_meals`, `saved_meal_items`) | The food diary | Supabase, Mumbai | The account is deleted |
| Water and steps (`health_samples`) | The diary and the streak | Supabase, Mumbai | The account is deleted |
| Finished workouts: exercises, sets, reps, weights, times (`workout_sessions`) | Training history and the next weights | Supabase, Mumbai | The account is deleted |
| AI use: calls a day (`ai_usage`), and how each went, how long it took and what it cost (`ai_calls`) | The daily limit | Supabase, Mumbai | The account is deleted |
| The words of a meal AI reads, at most 300 characters | To find the foods in it | The `parse-meal` function, then Google Gemini's free service. No name, email or account goes with them | Never stored by us. Google keeps them for 55 days to check for misuse, and may use them to improve its products, with no end given |
| Server logs: time, IP address and the place it points to, kind of app, account | Set by Supabase, to run the service | Supabase | 1 day on its free plan, 7 on Pro |

A row deleted in the app stays on the server with `deleted_at` set, so that the person's other phones drop it too. It goes with the account.

## With or without an account

| What | Why | Where | The choice | Gone when |
|------|-----|-------|------------|-----------|
| Crash reports: where the app broke, the type of error, phone model, versions, a random install ID | To fix crashes | Firebase Crashlytics | Account sheet, Send crash reports | 90 days |
| A spoken meal's sound | To turn it into words | The phone's own speech app, which may send it to its maker. AURA never gets it, only the words | Told on the first tap of the mic; typing does the same job | The maker's own policy |
| Files from Export my data | The person's own copy | Wherever they send them | Only when they ask | The phone's copy goes after an hour |

Steps are counted on the phone, by its sensor and by Google Play services. Only the day's number goes to the account.

## Answers for Play's Data safety form

Collected means sent off the phone; shared doesn't count companies that only work for us. Check both against [Play's help page](https://support.google.com/googleplay/android-developer/answer/10787469) when filling it in.

| Play's data type | What it is here | Collected | Shared | Purpose |
|------------------|-----------------|-----------|--------|---------|
| Name | From Google sign-in | Yes | No | Account management |
| Email address | Sign-in | Yes | No | Account management |
| User IDs | The account's ID, and Google's | Yes | No | Account management, app functionality |
| Other personal info | Birth date, sex | Yes | No | App functionality |
| Health info | Height, weight, diet, food, water, targets | Yes | No | App functionality |
| Fitness info | Activity level, steps, training plan, workouts | Yes | No | App functionality |
| Other user-generated content | The words of a meal AI reads | Yes | Yes, while the Gemini key is free | App functionality |
| Crash logs, diagnostics | Crash reports | Yes | No | Analytics |
| Device or other IDs | The random install ID in crash reports | Yes | No | Analytics |

- **All of it is optional:** the app works without an account, and crash reports can be turned off.
- **Encrypted on the way:** yes, everything goes over HTTPS.
- **People can ask for deletion:** yes, in the app, or on the website's deletion page.
- **Audio: no.** The phone's speech app hears the person, not this one.
- **Location: no.** The server's logs hold IP addresses, but nothing here uses them to find where someone is.
- **The words of a meal are shared because the Gemini key is on the free service.** There, Google may use them for its own products, and people may read them.

## When something changes

**Gemini's paid service.** The key is on the free one for now ([Google's terms](https://ai.google.dev/gemini-api/terms) for each). With billing on for the key's project, Google doesn't use the words for its products any more. Then change these, in one pull request:

- the Gemini part of the privacy policy, and the "Except for what Google may do" under it;
- the consent box (`consentText`), and the deletion page's line about the words of a meal;
- this page: where the words go, and "Shared", which becomes "No";
- the last test in `privacy_words_test.dart`.

It has to be the paid one before anyone in the EEA, Switzerland or the UK can use the app. Until then, nothing but the words of a meal may go to Gemini: the free service isn't for personal information.

**Supabase's Pro plan** brings backups. The policy already covers them: any there are go within 7 days.
