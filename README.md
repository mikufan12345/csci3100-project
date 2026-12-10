# Tabletop Game Playtesting Platform

Team: Tsang Chi Kiu, Wong Mo Tien.

CSCI3100 Option F. Studios are the tenants. Each studio has playtesters, rules arbiters, and a studio admin. The product does not take payments, does not gamble, and does not connect to CUHK systems. Demo data is synthetic. Every page is labeled “Course demonstration. Synthetic data only.”

Repository: https://github.com/mikufan12345/csci3100-project

Deployed at: https://csci3100-project-4bui.onrender.com/ — the health check `/up` returns 200 and a demo login was verified against the live site. The service runs on Render's free tier, so it spins down while idle and the first request after a quiet period can take ~40s to wake. **Note:** the free tier is only guaranteed up until **January 1, 2027**, after which the service and its database are removed.

The build specification is `docs/refined_proposal.md`.

## Features implemented

- Accounts. The first person to register a studio name is its admin. A later registration of that name, ignoring case, joins as a playtester and cannot self-assign a higher role. An admin can switch another member of the same studio between playtester and arbiter, and cannot change their own role.
- Story 1. An admin creates a game, adds and renames modules, saves a draft rulebook, and publishes it. Publishing can deprecate a module and name its replacement. A game has at most one public version. The previous public version is archived in the same transaction.
- Story 2. A playtester reads the studio’s public rulebook, logs a session, and submits feedback. The game page links each playtester only to their own feedback.
- Story 3. An admin or arbiter lists and filters the studio’s feedback and can set status to valid bug or working as intended while that version is still public.
- Business Rule 1. Feedback is stored only when the session has at least 30 minutes and at least 2 scenarios. A shorter session can still be saved. After feedback exists, playtime and scenario count stay frozen. Comments cannot be edited after submission.
- Business Rule 2. When a publish deprecates a module or sets its replacement, eligible feedback on that module in older versions is stamped `re_evaluation` inside the publish transaction, before the previous public version is archived. Eligible statuses are unreviewed and valid bug.
- Business Rule 3. Three distinct playtesters reporting the same module at the same severity create one escalation with priority escalated. A later distinct playtester joins that escalation. Archived feedback counts toward the three users and is not rewritten. The escalation report shows the distinct-playtester count, including those archived rows.
- Business Rule 4. Feedback on an archived version is read-only for every role. The Business Rule 2 stamp is the exception, and it runs before the archive is committed.
- Tenancy. Queries stay inside the signed-in user’s studio. Another studio’s id returns 404. A forbidden in-studio action returns 403.
- Title search on the studio’s games.

## Known limitations

- `config/master.key` is not in the current tree. It remains in history before `fd05dea`. That history was not rewritten.
- The schema enforces the rules `schema.rb` can reload: a case-insensitive unique studio name, a unique game-and-version-number pair, check constraints on role, status, severity, and priority, non-null columns, and `escalations.priority` defaulting to 1. Cross-table triggers were not added. `db:schema:load` cannot recreate plpgsql triggers from `schema.rb`. Rules that span tables stay in the models and services.
- The Business Rule 1 green commit `33179ca` has no GitHub Actions run of its own. See the submission record below.

## Versions and setup

- Ruby 3.3.8 (`.ruby-version`)
- Rails 7.1.6
- PostgreSQL 16

On Windows, put Ruby 3.3 ahead of any older Ruby on `PATH`. `config/database.yml` uses `host: localhost`. CI sets `DATABASE_URL` and does not depend on that host line.

```
bin/rails db:prepare
bin/rails db:seed
bin/dev
```

`bin/rails s` starts the server without the Procfile dev process.

## Tests

```
bin/rspec
bundle exec cucumber
bundle exec rake test:all
```

`bundle exec rake test:all` on this tree, on 2026-12-09, printed:

- RSpec: 174 examples, 0 failures
- Cucumber: 88 scenarios (88 passed), 1401 steps (1401 passed)
- Combined app/ coverage 616 / 634 (97.16%)

That run is local. It is not a GitHub Actions run.

To reproduce the Business Rule 1 example:

```
bin/rspec spec/models/feedback_spec.rb
bundle exec cucumber features/session_validation.feature
```

## Demo accounts

The password for every account is `PlaytestDemo!2026`. These are course demo logins.

| Email | Studio | Role |
|---|---|---|
| neon-admin@example.com | Neon Dice Co. | studio admin |
| neon-play@example.com | Neon Dice Co. | playtester |
| neon-arbiter@example.com | Neon Dice Co. | arbiter |
| dragon-admin@example.com | Dragon's Lair Designs | studio admin |
| dragon-play@example.com | Dragon's Lair Designs | playtester |
| dragon-arbiter@example.com | Dragon's Lair Designs | arbiter |

Each studio seed includes one game, two modules, one public version that includes both modules, and no feedback. Feedback in a demo is created through the UI.

## Submission record

- Repository: https://github.com/mikufan12345/csci3100-project
- Last pushed commit with a recorded Actions run: `51e3c5c` (current head of `main`)
- CI for that commit: https://github.com/mikufan12345/csci3100-project/actions/runs/48334648740 (success)
- Gap-fill commit: `08c62e7` (`feat: fill the remaining specification gaps`), plus the review fixes on branch `fill-specification-gaps`. The branch is pushed as PR #3: https://github.com/mikufan12345/csci3100-project/pull/3 (merged 2026-12-07).
- PR #4 (`review-fixes-and-restyle`): https://github.com/mikufan12345/csci3100-project/pull/4 (merged 2026-12-08).
- PR #5 (`fix/external-round2-test-cleanup`, external review round 2 fixes): https://github.com/mikufan12345/csci3100-project/pull/5 (closed; landed on `main` as squash commit `f2ac0d7`).
- `origin/main` is at `51e3c5c`.
- PR #3 CI for head `3e95495` (the review fixes, rewritten without the attribution footer): https://github.com/mikufan12345/csci3100-project/actions/runs/47155044642 (`test` passed, 55s). The earlier head `2d4dfae` passed in https://github.com/mikufan12345/csci3100-project/actions/runs/46864065460 (`test`, 59s).
- Deployed URL: https://csci3100-project-4bui.onrender.com/

## TDD example

Story 2’s feedback submit is gated by Business Rule 1.

- Red commit `803628e` adds `features/session_validation.feature` and the RSpec examples. The Actions run failed: https://github.com/mikufan12345/csci3100-project/actions/runs/45581944017
- Green commit `33179ca` adds the validation. It is on `origin/main`. No Actions run uses `33179ca` as its head. The green run linked in the submission record (head `51e3c5c`) contains it.

## Reused material

- Rails application template
- Devise
- Cucumber
- RSpec
- SimpleCov

## AI tools

- Development of this repository was assisted by AI coding agents: the pi harness, and Grok Build (xAI).
- The 2026-12-02 gap slice — the admin screens, schema constraints, course-demo label, and this README — was written with Grok Build (xAI). This file does not invent a tool list for earlier commits.
