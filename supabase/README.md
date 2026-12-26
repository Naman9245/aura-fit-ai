# AURA FIT AI: the server

A Supabase project: Postgres for everyone's own data and the shared food list, Auth for signing in, and two Edge Functions. The phone works without it. It's the copy that backs up an account and carries it to another phone. How sync works is in the [root README](../README.md#sync).

| Path | What it holds |
|------|---------------|
| `migrations/` | The whole database, one SQL file per change, applied in order. Each starts with what it does and why |
| `functions/parse-meal/` | Turns a typed meal into dishes and amounts, with Gemini. The app matches them to the food list |
| `functions/delete-account/` | Deletes the signed-in account. Its rows go with it |
| `functions/_shared/` | The Gemini adapter, with the model's price, and the error replies |
| `tests/security_test.sql` | Who can read and change what, the sync trigger, and the AI limits |
| `tests/sync_test.sql` | The server rules that the phone's sync relies on |
| `tests/check_catalogue.py`, `catalogue.sql` | That the food list in the app and the one on the server are the same, row for row |
| `tests/supabase_shim.sql` | Just enough of Supabase for all this to run on plain Postgres. Never run it on Supabase |
| `config.toml` | The Supabase CLI's settings |

## Checks

CI runs all of them on every pull request. By hand:

```bash
deno test supabase/functions    # the functions, with stand-ins for Supabase and Gemini
```

The two SQL files in `tests/` can also be pasted into a project's SQL editor, `security_test.sql` first. Each rolls itself back and leaves nothing behind.

## Rules

- **An applied migration never changes.** Supabase won't run it again, so the phone and the server would drift apart. Add a new one.
- **After applying one to the live project,** rename its file to the version Supabase recorded.
- **A new table of a person's own data** needs row-level security, the three policies, the `sync_stamp` trigger and an entry in `security_test.sql`.
- **To add or change a food,** follow [Rules for changing things](../README.md#rules-for-changing-things): the app carries a copy of the list, and the two have to match.

## Settings

`parse-meal` reads these from the project's Edge Function secrets:

| Name | What it's for |
|------|---------------|
| `GEMINI_API_KEY` | Needed. Without it the function answers `ai_unavailable`, and the app falls back to search and quick add. It's on Gemini's free service for now, where Google may use the words of a meal to improve its products: [what to change](../docs/data-map.md) when that does |
| `GEMINI_MODEL` | Another model than Gemini 3.5 Flash-Lite. Change the price in `_shared/gemini.ts` with it |
| `AI_PARSE_USER_LIMIT`, `AI_PARSE_TOTAL_LIMIT` | Meals read a day: 25 for one person and 20,000 for everyone, unless set. Gemini's free service has limits of its own, shown in Google AI Studio; past them the app falls back to search and quick add |

What people type is never logged, only how long a call took, what it cost and how it ended.
