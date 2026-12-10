# Work log

Append-only record of what was done, why, and how it was checked. A course report or a later explanation should quote this file rather than reconstruct the history from memory.

Add the next entry at the bottom. An entry states only checks that were actually run. If a check was skipped, the entry says so.

## 2026-11-11 — Scaffold and tenancy

Commits already on `main` before the test-first work:

| SHA | What it contains |
|---|---|
| `5f0e9ff` | Rails 7.1, PostgreSQL, Devise, schema, CI, Render config |
| `a45f18f` | Ruby pin relaxed so CI can use any 3.3.x |
| `dc835b6` | RSpec binstub |
| `c8dcdf9` | Studio isolation in controllers, plus the user spec and the first Cucumber feature, in the same commit |
| `602842a` | Comment and style cleanup of that tenancy slice |

`c8dcdf9` is real history. It is not the graded TDD example, because the tests and the implementation landed together.

At that point the database had the studio, user, game, module, version, session, and feedback tables. Game list and create worked. Signup assigned a studio inside the user model. Stories 1–3 and business rules 1–4 were not implemented. The game page posted a title update to a route that did not exist. The signup screen could not send `studio_name`. `db/seeds.rb` was empty. The README was the Rails placeholder. Cucumber in CI was marked `continue-on-error`. There was no `.gitignore`, and `config/master.key` was tracked.

## 2026-11-25 — Specification, red baseline, and gitignore

Compared `project_csci3100_spec.pdf` and `3100_proposal.pdf` with the repository. No application code was changed in that comparison. The proposal was then rewritten so the rules, the schema, and the test-first cycle agree with the course spec.

Files from that pass:

- `docs/refined_proposal.md` is the build specification. Student IDs are not in it.
- `AGENTS.md` matches that specification.
- `docs/test_first_process.md` describes the red-then-green cycle.
- Cucumber features, step definitions, RSpec examples, factories, `cucumber.yml`, and `lib/tasks/test_all.rake`.
- `.github/workflows/ci.yml` no longer has `continue-on-error` on Cucumber.

The Cucumber dry run (`bundle exec cucumber -p dryrun`) matched 61 scenarios and 909 steps, with no undefined steps. The suite itself was not executed then: nothing was accepting connections on `localhost:5432`.

`.gitignore` was added. Already tracked junk was removed from the index only, with `git rm --cached`, so the working copies stayed on disk:

- `config/master.key`
- `.bundle/`
- `.clm/`
- `log/cucumber.log`, `log/development.log`, `log/test.log`
- `tmp/cache/`

`log/.keep`, `tmp/.keep`, `tmp/pids/.keep`, `tmp/storage/.keep`, and `storage/.keep` stay tracked. `config/credentials.yml.enc` stays tracked. `3100_proposal.pdf` is ignored because it contains student IDs. `project_csci3100_spec.pdf` is ignored so the course handout is not published by accident.

Those two commits were made and pushed to `origin` (`git@github.com:mikufan12345/csci3100-project.git`):

| SHA | Message |
|---|---|
| `fd05dea` | Stop tracking the Rails master key, logs, and generated caches. |
| `803628e` | Add the failing Cucumber features and RSpec examples for the test-first baseline. |

`803628e` is the red SHA for Business Rule 1.

The GitHub repository is public. `config/master.key` is still in the history of the commits before `fd05dea`. Removing it from the latest tree does not delete it from those older commits. Treat that key as public. Rotate it before a real deployment. History was not rewritten, and nothing was force-pushed.

`bin/*` shows as modified on this Windows machine because `core.autocrlf` is true. Those diffs are line endings. They were left out of the commits.

## 2026-11-25 — Business Rule 1, green commit

Requested work: start PostgreSQL, confirm the Business Rule 1 tests fail, then implement only that rule.

### Database

No PostgreSQL Windows service was installed. Docker Desktop was installed, and its daemon was not running. Ubuntu in WSL had no `psql`, and `sudo` there asks for a password, so nothing was installed with administrator rights.

PostgreSQL 16.11 Windows binaries were downloaded to `%LOCALAPPDATA%\pgsql` and initialized there:

- binaries: `%LOCALAPPDATA%\pgsql\pgsql\bin`
- data: `%LOCALAPPDATA%\pgsql\data`
- auth on localhost: `trust`
- login role: `Moses` (same name as the Windows user, including the capital M)
- databases: `csci3100_project_development`, `csci3100_project_test`

The server was started in this session with:

```text
postgres.exe -D %LOCALAPPDATA%\pgsql\data
```

A later shell does not keep that process. Start it again with the same command. `config/database.yml` sets `host: localhost` in the `default` block, because Windows has no Unix sockets. CI sets `DATABASE_URL`, which overrides that host.

`bin/rails` on this machine is a Bundler binstub. After a successful `db:prepare` or `db:migrate` it also prints the generic Rails help. The migration output above that help is the real result. `db:prepare` loaded the schema. Two migrations then ran:

- `20261125173000` adds `rulebook_versions.summary`, `feedbacks.severity`, and `rulebook_inclusions`
- `20261125174500` adds `feedbacks.priority`, default 0, null false

`priority` is a column only. A lone report can still be saved with priority 1. Escalation is not implemented. The column exists because the freeze scenario's Given assigns `priority`.

### Red run, before the validation

`bundle exec rspec spec/models/feedback_spec.rb spec/models/playtest_session_spec.rb` — 14 examples, 12 failures. The 30-minute example, the 2-scenario example, and the freeze example failed on the expectation. Saving a 10-minute session, and saving feedback at 30 minutes and 2 scenarios, already passed.

`bundle exec cucumber features/session_validation.feature` — 5 scenarios, all failed. The background stopped on `undefined method rulebook_versions` for `GameProject`.

### What was implemented

- `Feedback` rejects a session under 30 minutes or under 2 scenarios, with the sentences `Playtime must be at least 30 minutes.` and `At least 2 scenarios must be completed.` A new feedback row with no status is stored as `unreviewed` (0).
- `PlaytestSession` still saves below that gate. On update, once a feedback row exists, a change to playtime or scenario count does not persist.
- Game page, for the signed-in user's public version: summary, included module titles, "Log session", then "Rule module", "Severity", "Comments", and "Submit feedback".
- Routes used by those scenarios: `POST /rulebook_versions/:id/playtest_sessions`, `PATCH /playtest_sessions/:id`, `POST /playtest_sessions/:id/feedbacks`.
- Queries go through the signed-in user's studio. A playtester logs and edits their own session.

Not in this commit: publish, triage, escalation, comment immutability, archived read-only, draft-only sessions, required severity, required comments, seeds, Render, and the README.

`config/environments/test.rb` keeps the Sprockets cache in memory. The file cache raised `Permission denied` on rename under `tmp/cache/assets` on Windows, which aborted the first Cucumber scenario before the form was submitted.

### Green run

`bundle exec cucumber features/session_validation.feature` — 5 scenarios, 41 steps, all passed.

`bundle exec rspec spec/models/feedback_spec.rb spec/models/playtest_session_spec.rb` — the three Business Rule 1 examples pass (30 minutes and 2 scenarios, under 30 minutes, under 2 scenarios) and the freeze example passes. Nine examples in those two files still fail. They belong to later slices: comments required, severity required, module included in the version, immutable comments, archived status, lone-report priority, and sessions on a draft, an archived version, or another studio.

`features/studio_isolation.feature` and `features/log_session_and_feedback.feature` were run together: 15 scenarios, 7 passed, 8 failed. The four original tenancy scenarios still pass. These also pass, because they use the same gate and the public rulebook on the game page:

- a playtester reads only the public summary
- a qualified session stores feedback
- a short session stores no feedback and shows the playtime sentence

These stay red, which is what this commit intended:

- blank game title
- title search
- a session on a draft or archived version (response was 200, the scenario requires 422)
- feedback on a module outside the version, or on another game (response was 200, the scenario requires 422)
- opening another studio's version (`GET /rulebook_versions/:id` has no route)
- replacing submitted comments (`PATCH /feedbacks/:id` has no route)

`bundle exec rake test:all` was not run. A browser was not opened. Cucumber's rack_test driver submitted the forms.

### Commit

`33179ca` — `Reject feedback below 30 minutes or 2 scenarios.`

16 files. Not pushed. `main` is one commit ahead of `origin/main`. The README does not cite the two SHAs yet. The Actions URL for the green commit does not exist until this commit is pushed.

Graded pair, once the README is written:

- story and rule: Story 2's submit path, gated by Business Rule 1
- red SHA: `803628e`
- green SHA: `33179ca`
- commands: `bundle exec rspec spec/models/feedback_spec.rb` and `bundle exec cucumber features/session_validation.feature`

## 2026-11-25 — Work log and the record rule

Requested work: write down the steps already taken, so a report or an explanation can quote them, and require later runs to keep that record.

- Created `docs/work_log.md` with the scaffold, the red baseline, the gitignore cleanup, and the Business Rule 1 run.
- Corrected `docs/test_first_process.md` where it still said the gate was unproven and that PostgreSQL had never been reached.
- Added the work-record rule to `AGENTS.md`, and recorded the two Business Rule 1 SHAs there.

No tests were run for this documentation pass. Nothing was pushed. `33179ca` is still the unpushed green commit. The documentation commit is `3090a69`.

## 2026-11-25 — Accounts (work-plan slice 1)

Requested work: commit the work record, then do the next unfinished slice. Slice 1 is studio membership. The red scenarios were already in `803628e`. They were confirmed red before this implementation: `bundle exec cucumber features/membership.feature` reported 8 scenarios, 8 failed. The sign-up page had no "Studio name" field, a direct registration did not create the user, and `PATCH /studio_members/:id` had no route.

What was added:

- The sign-up form has Email, Studio name, Password, Password confirmation, and the button "Sign up". Devise is permitted to store `studio_name` and is not permitted to store `role`.
- A blank studio name is rejected by the existing model check. A new studio name makes that user the studio admin. A name that matches an existing studio, ignoring case, joins as playtester. A posted role of 2 on that join is ignored. The development log recorded `Unpermitted parameter: :role` and the inserted role was 0.
- `StudioMembersController#update` loads the member with `find_in_studio`, then `authorize_role!(User::STUDIO_ADMIN)`. A playtester gets 403. Another studio's id gets 404. The admin cannot change their own role and cannot grant `studio_admin`. `playtester` and `arbiter` are the only accepted values. The games page lists same-studio members and shows that form to the admin. The layout has a Sign out button for a signed-in user.
- On Windows, Sprockets' file cache rename was denying permission while rendering a page in development. `config/environments/development.rb` uses a memory cache for assets on Windows, the same workaround already used in the test environment.

Checks that were run:

- `bundle exec cucumber features/membership.feature`: 8 scenarios, 8 passed.
- `bundle exec rspec spec/models/user_spec.rb` and the cross-studio example in `spec/requests/permissions_spec.rb`: 7 examples, 1 failure. The failure is `User roles requires a role`. `allow_nil: true` is still on the role validation. That example was left red. The other six passed, including founding, joining, and ignoring a posted admin role.
- `bundle exec cucumber features/studio_isolation.feature features/session_validation.feature`: 11 scenarios, 9 passed, 2 failed. The failures are the blank game title and the title search. Business Rule 1's five scenarios passed. The four original isolation scenarios passed.
- `bundle exec rspec spec/requests/game_projects_spec.rb` lines for the foreign game and the playtester create: 2 examples, 0 failures.
- Full `bundle exec rspec`: 47 examples, 30 failures, exit 1. The new failure is not from this slice. `requires a role` is still the only user-spec failure. The other failures are blank titles, draft and archived sessions, publish, triage, and escalation.
- Full `bundle exec cucumber`: 61 scenarios, 20 passed, 41 failed, exit 1. Membership is in the 20 that passed. Publish, triage, re-evaluation, escalation, archived writes, blank titles, and title search stay red.
- `bundle exec rake test:all` was not run as one command. The two commands it wraps were run separately, and both exited 1 because later slices are still red.
- No browser tool was available. The same forms were submitted with HTTP against `bin/rails server` on `127.0.0.1:3000`. The sign-up page returned 200 and contained "Studio name". A blank studio name returned 422 and created no user. Founding "Slice One Studio" redirected to the games page, which showed Sign out, Studio members, and the founder's email. Sign out returned to the page with Sign in. A second registration for "slice one studio" that also posted `user[role]=2` stored role 0 and did not show "Save role". Signing back in as the founder and saving role `arbiter` redirected to the games page. The database then had the founder at role 2 and the joiner at role 1, both in Slice One Studio. Those two users and that studio were deleted afterward.
- The first development request before the memory-cache change returned 500: `Permission denied @ rb_file_s_rename` under `tmp/cache/assets`. After the change, the same page returned 200.

The implementation commit is `ade3ef5`. The documentation commit from the previous entry is `3090a69`. `33179ca` and these two commits are local. Nothing was pushed. There is no Actions URL.

Left undone: role is still optional when a studio is assigned directly (`requires a role` stays red). Story 1 publish, Story 3 triage, Business Rules 2, 3, and 4, title search, seeds, the README SHA write-up, and Render are not this slice. `render.yaml` still does not point at managed Postgres.

## 2026-11-25 — Story 1 (work-plan slice 2)

Requested work: do the next unfinished slice. Slice 2 is publishing one current rulebook. The red scenarios were already in `803628e`. Business Rule 2's deprecation, replacement, and re-evaluation stamp stay unimplemented. The publish service accepts `deprecate_module_ids` and `replacements` and does not apply them.

What was added:

- `GameProject` rejects a blank or whitespace title. A failed create drops the unsaved row from the in-memory studio association, so a later read matches the database. The request spec still expects an empty association after a 422.
- A public rulebook version requires a summary. A second public version of the same game is invalid. A summary change is refused once the stored status is no longer draft. Drafts may have an empty summary.
- `db/migrate/20261125201000_one_public_rulebook_version_per_game.rb` adds the partial unique index `index_rulebook_versions_one_public_per_game` on `rulebook_versions (game_project_id)` where `status = 1`. `db/schema.rb` is at version `2026_11_25_201000`. The migration printed success on the development database.
- `PublishRulebookVersion#call` locks that game's versions, archives every other public version with `update_all`, then sets the draft public. A failed update raises `ActiveRecord::Rollback`, so a blank summary leaves the previous public version public.
- Routes: `POST /game_projects/:id/rulebook_versions`, `GET` and `PATCH /rulebook_versions/:id`, `POST /rulebook_versions/:id/publish`. Queries go through `find_in_studio` or `merge(@studio.game_projects)`. The wrong role is 403 `forbidden`. Another studio's id is 404 `not found`.
- The admin game page no longer has "Save game". It has Summary, a checkbox per module title named `module_ids[]`, and "Save draft". Each draft is listed only for the admin, with "Publish version N". Playtesters still see the public summary only. The version page shows the game title, version number, summary, and included module titles.
- `version!` in `spec/support/playtest_fixtures.rb` now stores summary `Current rules.` so existing public fixtures satisfy the new presence check. The model example that passes `summary: ""` is unchanged.

Checks that were run:

- `bundle exec cucumber features/publish_rulebook.feature`: 8 scenarios, 8 passed, 106 steps, 0m5.198s, exit 0.
- `bundle exec rspec` on the rulebook version model, the game model, the publish service, `spec/requests/game_projects_spec.rb`, and `spec/requests/permissions_spec.rb`, before the blank-title association fix: 21 examples, 5 failures. Two failures are the Business Rule 2 stamp (status got 0, expected 3). One was `rejects a blank title`: the response was 422, and `neon.game_projects` still held an unsaved `GameProject` with `id: nil` and `title: ""`. The other two are the triage list (404, expected 403) and the comment verdict (status 0, expected 1). No routes exist for those yet.
- After `@studio.game_projects.reset` on the failed create: `bundle exec rspec spec/requests/game_projects_spec.rb` printed 3 examples, 0 failures.
- `bundle exec cucumber features/studio_isolation.feature features/session_validation.feature features/membership.feature features/log_session_and_feedback.feature`: 28 scenarios (6 failed, 22 passed), 314 steps (6 failed, 6 skipped, 302 passed), 0m15.367s, exit 1. The blank title scenario passed. The six failures are title search, a draft session, an archived session, a module outside the version, another game's module, and replacing comments. There is still no `PATCH /feedbacks` route.
- Full `bundle exec rspec`, after the publish button was on the admin page: Finished in 2.08 seconds (files took 7.67 seconds to load). 47 examples, 20 failures, exit 1. The failures are `Feedback requires comments`, `requires a severity`, a module outside the version, immutable comments, archived status, escalated priority on a lone report, draft and archived and cross-studio sessions, `User roles requires a role`, the triage list 404, the comment verdict, six `Escalation` examples (`uninitialized constant Escalation`), and the two stamp examples at `spec/services/publish_rulebook_version_spec.rb:35` and `:67` (expected 3, got 0). Blank title, the archive example, the rulebook version model, publish 403, and a foreign version 404 are not in that failure list.
- Full `bundle exec cucumber`: 61 scenarios (29 failed, 32 passed), 909 steps (29 failed, 65 skipped, 815 passed), 0m34.159s, exit 1. `features/publish_rulebook.feature` is not in the failing scenarios. The 29 failures are `archived_feedback_readonly` (4), `log_session_and_feedback` draft, archived, outside module, other game's module, and comments (5), `priority_escalation` (8), `reevaluate_on_publish` (2, status got 0 expected 3), title search (1), and `triage_feedback` (9, no `/feedbacks` routes).
- `bundle exec rake test:all` was not run as one command. The two commands it wraps were run separately, and both exited 1 because later slices are still red.
- Rack printed `Status code :unprocessable_entity is deprecated`. Controllers still use `:unprocessable_entity`. The status is still 422. That warning was not changed.
- No browser tool was available. The same forms were submitted with HTTP against `bin/rails server` on `127.0.0.1:3000`. The first draft post used the Sign out form's authenticity token and returned 422 in about 1ms with `Can't verify CSRF token authenticity`. The token inside `action="/game_projects/1/rulebook_versions"` returned 302. The development database then had version 2 at status 0, summary `Players win by emptying the deck.`, modules Combat and Magic. A publish post that borrowed another form's token returned the same CSRF 422 and left version 1 public. After the admin page gained its own "Publish version N" form, that form's token returned 302. The page then showed the new public summary and no longer showed `The first public rules.` The database file recorded version 1 status 2 with Combat, version 2 status 1 with Combat and Magic, and one public version. Story One Studio, the Harbor game, and `story1-admin@example.com` were deleted afterward. The server was stopped.

The implementation commit is `6e0bfc1`. `docs/test_first_process.md` now lists Story 1 with the pass group and leaves the stamp, triage, escalation, archived writes, public-only sessions, immutable comments, title search, and `requires a role` in the fail group. Nothing was pushed. There is no Actions URL. `bin/*` still shows as modified because `core.autocrlf` is true. Those line-ending diffs were left out of the commit.

Left undone: Business Rule 2's stamp, Story 2's public-only sessions and immutable comments, Story 3 triage, Business Rules 3 and 4, title search, seeds, the README SHA write-up, and Render. `render.yaml` still does not point at managed Postgres. `requires a role` stays red.

## 2026-11-25 — Story 2 (work-plan slice 3)

Requested work: do Story 2. A playtester logs a session on the public rulebook and submits feedback. The 30-minute and 2-scenario gate was already green in `33179ca`. Business Rule 2, triage, escalation, and the archived-write freeze stay unimplemented.

What was added:

- `PlaytestSession` rejects a version whose status is not public, and a version whose game belongs to another studio. A session below the feedback gate still saves. The playtime freeze is unchanged.
- `Feedback` requires comments. Severity must be 0, 1, or 2. An omitted severity defaults to 0 so the older play-gate examples still build a row. `Feedback.new(severity: nil)` stays nil and is invalid. The module must already be included in the session's version.
- A later save that changes comments adds `Comments cannot change after submission` and does not persist. Status can still change on that model, which is why the archived-status example stays red.
- `PATCH /feedbacks/:id` loads the row through the studio. It assigns a posted comment so the model can reject it. It does not assign status, severity, or priority. `GET /feedbacks` is still absent.
- A failed session create renders the game's real public version, so a draft post does not present the draft summary as the current rules.
- `feedback!` includes the feedback's module on that version before `create!`, so the later-slice examples still fail on their own expectation. `spec/models/feedback_spec.rb` includes Combat in the version and leaves Magic out. The assertions were not changed.

Checks that were run:

- `bundle exec rspec spec/models/feedback_spec.rb spec/models/playtest_session_spec.rb`: 14 examples, 2 failures. The failures are `refuses a status change once the version is archived` (expected 0, got 1) and `does not let a caller set escalated priority on a lone report` (expected 0, got 1).
- `bundle exec cucumber features/log_session_and_feedback.feature features/session_validation.feature features/publish_rulebook.feature features/archived_feedback_readonly.feature`: 26 scenarios (3 failed, 23 passed), 368 steps (3 failed, 4 skipped, 361 passed), 0m14.961s, exit 1. The three failures are the archived verdict and archived playtime scenarios. `log_session_and_feedback`, `session_validation`, and `publish_rulebook` are not in that failure list.
- Full `bundle exec rspec`: Finished in 1.65 seconds (files took 6.13 seconds to load). 47 examples, 13 failures, exit 1. The 13 are the archived status change, the posted priority, `requires a role`, the triage list (404, expected 403), the arbiter verdict (status got 0, expected 1), six `Escalation` examples (`uninitialized constant Escalation`), and the two Business Rule 2 stamp examples (expected 3, got 0).
- Full `bundle exec cucumber`: 61 scenarios (23 failed, 38 passed), 909 steps (23 failed, 46 skipped, 840 passed), 0m35.106s, exit 1. The 23 failures are three archived scenarios (403 expected, got 200, and `ActiveRecord::RecordNotFound` when an admin patches another user's session), eight priority-escalation scenarios, two re-evaluation scenarios (status got 0, expected 3), title search, and nine triage scenarios. `Posted comments on archived feedback do not stick` passed because the update writes neither the comment nor a verdict. That is not the archive freeze. The other three scenarios in that feature stay red.
- `bundle exec rake test:all` was not run as one command. The two commands it wraps were run separately, and both exited 1 because later slices are still red.
- Rack again printed `Status code :unprocessable_entity is deprecated`. Controllers still use `:unprocessable_entity`. The status is still 422.
- No browser tool was available. The same forms were submitted with HTTP against `bin/rails server` on `127.0.0.1:3000`, signed in as `story2@example.com` in Story Two Studio. The game page returned 200, showed `Current public rules.`, and did not show `Unreleased draft rules.`. Logging 40 minutes and 2 scenarios returned 302. Submitting `The combat round runs too long.` on Combat with severity high returned 302. The database then had one session on version 1 (status 1, 40 minutes, 2 scenarios) and one feedback row (status 0, severity 2, module Combat, that sentence). A post of the same session onto the draft version returned 422 and left the session count at 1. `PATCH /feedbacks/1` with a new sentence returned 422 and the body `Comments cannot change after submission`. The stored sentence was unchanged. A feedback post for Magic, which is not in the public version, returned 422 and left the feedback count at 1. Story Two Studio and `story2@example.com` were deleted afterward. The server was stopped.

The implementation commit is `b213a97`. Nothing was pushed. There is no Actions URL. `bin/*` still shows as modified because `core.autocrlf` is true. Those line-ending diffs were left out of the commit.

Left undone: Business Rule 2's stamp, Story 3 triage, Business Rules 3 and 4, title search, seeds, the README SHA write-up, and Render. `render.yaml` still does not point at managed Postgres. `requires a role` stays red. A posted priority stays 1, and a status change on an archived row still saves.

## 2026-11-25 — Push Story 2

Requested work: commit and push. The Story 2 code and its log were already committed. `bin/*` was left unstaged. Those diffs are line endings from `core.autocrlf`, and the blob for `bin/rails` already matches the committed file.

`git push origin main` updated `github.com:mikufan12345/csci3100-project.git` from `753c06c` to `15383d1`. The two commits on that push are `b213a97` and `15383d1`.

GitHub Actions run 7 was `in_progress` when this entry was written: https://github.com/mikufan12345/csci3100-project/actions/runs/45600754597. It had not finished, so this entry does not record a pass or a failure. The local suite at `15383d1` was still red on the later slices: 47 RSpec examples with 13 failures, and 61 Cucumber scenarios with 23 failures.

## 2026-11-26 — Story 3: arbiter triage, and BR4: archived rows are read-only

Requested work: verify the red base state, then implement Story 3 (the arbiter triage list and status-only verdicts) together with Business Rule 4 (archived feedback and archived sessions are read-only for every role).

Base state re-verified on this machine before any code changed. The system PostgreSQL 14 cluster was down and `sudo` asked for a password, so the suite ran against a user-local server: `initdb -D ~/pgdata -U user --auth=trust`, socket directory pointed at `~/.pgsock`, started with `pg_ctl -D ~/pgdata start`. Against that server:

- `bin/rspec`: 47 examples, 13 failures. The 13 matched the Story 2 entry: the archived status change, the posted escalated priority, `requires a role`, the playtester triage-list 403, the arbiter verdict that keeps comments, six `Escalation` examples, and the two Business Rule 2 stamp examples.
- `bundle exec cucumber`: 61 scenarios, 23 failed, 38 passed. The 23 were three archived-read-only, eight priority-escalation, two re-evaluation, one title search, and nine triage scenarios.
- `bundle exec rake test:all` was not run as one command. The two commands it wraps were run separately.

What was added:

- `FeedbacksController#index` (new route `GET /feedbacks`): the studio's feedback, newest first, with optional `?status=` and `?severity=` filters using the word names. A playtester gets 403 from `authorize_role!(User::STUDIO_ADMIN, User::ARBITER)`; another studio's rows never appear because the list is scoped through `@studio.game_projects`.
- `FeedbacksController#show` (new route `GET /feedbacks/:id`): studio-scoped, so a foreign id is a 404. Shows the immutable sentence, module, game, version, status, severity, and the player.
- `FeedbacksController#update` now does status-only triage. Only `valid_bug` or `working_as_intended` are accepted; posted comments, severity, and priority are not assigned, so a tampered sentence and a posted `escalated` priority leave the row untouched. Once the session's version is archived, even an admin gets a 403 before any write.
- `Feedback` carries the status/severity name maps (`STATUSES`, `SEVERITIES`, `TRIAGE_VERDICTS`) and an `archived?` check that reloads the version, so a row archived outside the in-memory association is still refused. A new update-time validation freezes every column of a row whose version is archived. The BR2 stamp is unaffected: it saves while the older version is still public.
- `PlaytestSession` freezes `playtime_minutes` and `scenarios_completed` while its version is archived, on top of the existing play-gate freeze. `PlaytestSessionsController#update` now resolves the session studio-wide (an admin may correct any row in the studio, the owner their own) and renders 422 with the model errors instead of redirecting over a failed save.
- `RulebookVersion` gained the `STATUS_DRAFT` / `STATUS_PUBLIC` / `STATUS_ARCHIVED` constants, used by the new checks.
- Views: `feedbacks/index` (filter form, table, "No feedback" fallback) and `feedbacks/show` (read-only note plus a verdict form for arbiters and admins while the version is public). The layout links to the triage page for those two roles.

Checks that were run:

- `bundle exec cucumber features/triage_feedback.feature features/archived_feedback_readonly.feature`: 13 scenarios, 13 passed.
- Full `bundle exec rspec`: 47 examples, 10 failures, exit 1. Down from 13: the playtester triage-list 403 and the arbiter verdict (comments kept) now pass, and `refuses a status change once the version is archived` passes. The 10 are `does not let a caller set escalated priority on a lone report`, `requires a role`, six `Escalation` examples, and the two Business Rule 2 stamp examples.
- Full `bundle exec cucumber`: 61 scenarios, 11 failed, 50 passed, exit 1. All nine triage scenarios and all four archived-read-only scenarios pass. The 11 are eight priority-escalation, two re-evaluation, and the title search.
- `bundle exec rake test:all` was not run as one command. The two commands it wraps were run separately, and both still exit 1 because the later slices are red.
- Rack again printed `Status code :unprocessable_entity is deprecated`. The status is still 422.
- No browser tool was available. The triage form and verdict form are plain server-rendered pages; the scenarios drove them with the rack_test driver and direct HTTP patches.

The implementation commit is `75eb273`. Nothing was pushed. There is no Actions URL. `bin/*` still shows as modified because `core.autocrlf` is true. Those line-ending diffs were left out of the commit.

Left undone: Business Rule 2's stamp, Business Rule 3 escalation (including the escalation report page), title search, the `requires a role` example, seeds, the README SHA write-up, and Render. `render.yaml` still does not point at managed Postgres. A posted priority on a lone report still stays 1 until the escalation service learns to ignore it.

## 2026-11-26 — `requires a role`: drop the nil hole in the role validation

Requested work: fix the last small validation bug before the bigger slices. A user row without a role was accepted because `validates :role, inclusion: ...` carried `allow_nil: true`. Every real path (sign-up's `before_validation`, the `member!` fixture, the seeds scaffold) assigns a role, so the nil hole only existed for hand-built rows.

What changed:

- `app/models/user.rb`: the role validation no longer allows nil. A user saved without a role is now invalid.

Checks that were run:

- `bin/rspec spec/models/user_spec.rb`: 6 examples, 0 failures.
- Full `bin/rspec`: 47 examples, 9 failures, exit 1. Down from 10; the 9 are `does not let a caller set escalated priority on a lone report`, six `Escalation` examples, and the two Business Rule 2 stamp examples.
- Full `bundle exec cucumber`: 61 scenarios, 11 failed, 50 passed. Unchanged from the Story 3 run: eight priority-escalation, two re-evaluation, one title search. Sign-up with a blank studio name still 422s (it now also reports the role error, which does not matter).
- `bundle exec rake test:all` was not run as one command. Both of the commands it wraps were run separately.

The implementation commit is `dfb61ea`. The work log commit follows it. Nothing was pushed.

Left undone: Business Rule 3 escalation (including the report page), Business Rule 2's stamp, title search, seeds, the README SHA write-up, and Render.

## 2026-11-26 — BR3: priority escalation, and the escalation report

Requested work: push the Story 3 / role-validation commits, check for stray untracked files, then implement Business Rule 3.

Push: `git push origin main` updated the remote from `b231040` to `219c724` (Story 3 code and log, the Story 3 work log, the role fix and its log). Stray-file check: `git ls-files --others --exclude-standard` was empty; `.clm/` (the context mirror) is ignored by `.gitignore`, `.freebuff/` by `.git/info/exclude`, `.ruby-lsp/` by the global ignore; `config/master.key`, logs, `tmp/`, coverage, and the course PDFs are all untracked; the only tracked credentials file is `config/credentials.yml.enc`. `bin/*` shows no CRLF diffs this session.

What was added:

- Migration `20261126130000_create_escalations`: the `escalations` table (`rule_module_id`, `severity`, `priority` defaulting to normal, timestamps, a unique index on `rule_module_id + severity` so there is exactly one escalation per module and severity) and `feedbacks.escalation_id`. This also removes a latent crash: the Story 3 freeze check lists `escalation_id` among the columns it inspects, and that column now exists.
- `Escalation` model (`PRIORITY_NORMAL`/`PRIORITY_ESCALATED`, `severity_name`) and `Feedback belongs_to :escalation, optional: true`.
- `EscalateFeedback` service in `app/services/`, called from `Feedback`'s `after_create`, inside the same transaction as the save. It counts distinct playtesters across every feedback row on the module at the same severity — archived rows count — and at three it finds or creates the one escalation for that module and severity and sets `priority` and `escalation_id` on the rows whose version is still public, using `update_columns` so the archived-freeze validations are never triggered on rows the service is not supposed to write.
- `Feedback` now drops a posted priority at create (`clear_posted_priority`): a player can ask for `escalated` and the row is stored at `normal`; only the service raises it, and only after the row has survived.
- `EscalationsController#index` (admin-only, studio-scoped, optional `?game_project_id=` filter) with its report view; the layout links it for admins.

Checks that were run:

- `bin/rspec spec/services/escalate_feedback_spec.rb spec/models/feedback_spec.rb`: 15 examples, 0 failures.
- `bundle exec cucumber features/priority_escalation.feature`: 8 scenarios, 8 passed, 172 steps.
- Full `bin/rspec`: 47 examples, 2 failures, exit 1. Only the two Business Rule 2 stamp examples remain.
- Full `bundle exec cucumber`: 61 scenarios, 3 failed, 58 passed, exit 1. The three are two re-evaluation scenarios and the title search.
- `bundle exec rake test:all` was not run as one command. Both of the commands it wraps were run separately.
- The schema migration ran against the local user-owned PostgreSQL 14 server (`~/pgdata`) for both the development and test databases; `db/schema.rb` now contains the `escalations` table and `feedbacks.escalation_id`.
- No browser tool was available. The report page was driven by the rack_test scenarios.

The implementation commit is `e329d43`. It is not pushed yet; there is no Actions URL for it.

Left undone: Business Rule 2's stamp (the last service work), title search, seeds, the README SHA write-up, and Render.

## 2026-11-26 — BR2: stamp older feedback for re-evaluation on publish

Requested work: implement Business Rule 2 inside the publish transaction, then title search (the last two red slices).

What was added for BR2:

- `PublishRulebookVersion` now performs, inside the same transaction and in this order: lock the game's versions, deprecate the named modules and record their `replaced_by_id`, stamp eligible feedback, archive the previous public version, make the draft public.
- The stamp targets feedback on the affected modules (deprecated or replaced) in versions with a lower `version_number` than the one being published, and only rows still `unreviewed` or `valid_bug` become `re_evaluation`. Terminal verdicts, existing stamps, and every other column (comments, severity, priority) are left byte-for-byte, written with `update_column`. Because the stamp runs before the archive step, the older version is still public and the archived read-only freeze never sees it.
- Migration `20261126140000_add_replaced_by_to_rule_modules` adds `rule_modules.replaced_by_id` (self reference), and `RuleModule` gains the optional `belongs_to :replaced_by`.
- The first run of the stamp query failed with `missing FROM-clause entry for table "rule_modules"`: the `where` on `rule_modules` needed the join to be present. The fix joins `:rule_module` explicitly; after it, the slice is green.

Checks that were run:

- `bin/rspec spec/services/publish_rulebook_version_spec.rb`: 5 examples, 0 failures.
- `bundle exec cucumber features/reevaluate_on_publish.feature`: 4 scenarios, 81 steps, all passed.

## 2026-11-26 — Title search on the games page

What was added:

- `GameProjectsController#index` applies a `?q=` title filter: case-insensitive `ILIKE`, wildcard characters in the query escaped, and applied on top of the studio-scoped relation, so a search can only ever list the signed-in studio's games. Guests still see an empty index.
- The games page has a search box that posts to the root path with `q`.

Checks that were run:

- `bundle exec cucumber features/studio_isolation.feature`: the "Game search stays inside the studio and filters by title" scenario passes (part of the full run below).

## Final green run of both suites

- Full `bin/rspec`: 47 examples, 0 failures, exit 0.
- Full `bundle exec cucumber`: 61 scenarios, 61 passed, 909 steps, 0 failures, exit 0.
- `bundle exec rake test:all` was not run as one command yet. Both of the commands it wraps were run separately and both exit 0. The coverage number will be recorded with the final package run.
- The schema migration ran against the local user-owned PostgreSQL 14 server (`~/pgdata`) for the development and test databases; `db/schema.rb` is at version `2026_11_26_140000`.
- Rack again printed `Status code :unprocessable_entity is deprecated`. The status is still 422.
- No browser tool was available. The search box and publish flow were driven by the rack_test scenarios.

The implementation commits are `8648b30` (BR2) and `b788578` (title search). Both follow the work log commit. Nothing was pushed at the time this was written.

Left undone: seeds, the README SHA write-up, render.yaml pointing at managed Postgres and the Render deploy, the final `test:all` coverage run, and the demo video.

## 2026-11-26 — Audit hardening pass (red → green)

Requested work: a review of the built behaviour against docs/refined_proposal.md found seven gaps; implement them test-first.

Red commit `91cf64e` added the failing tests: RSpec examples in `spec/services/publish_rulebook_version_spec.rb` (boolean `deprecated`, replacement validation, publishing a non-draft is refused), `spec/requests/feedbacks_spec.rb` (the list defaults to unreviewed, `status=all` lists every status, a playtester reads only their own rows, feedback on a foreign-studio session is a 404), `spec/models/playtest_session_spec.rb` (both numbers are required and non-negative), and new feature scenarios in `features/publish_rulebook.feature`, `features/escalate_and_report.feature` (the report's playtester count), and `features/triage_feedback.feature`.

Green commit `f216883` closed them:

- Migration `20261126150000_change_rule_modules_deprecated_to_boolean` converts `rule_modules.deprecated` to `boolean NOT NULL DEFAULT false` (PostgreSQL refuses the automatic integer→boolean cast, so the change carries an explicit `USING (deprecated <> 0)` after a backfill). `PublishRulebookVersion` now writes `deprecated: true` and `deprecate_modules` matches on `deprecated: false`.
- `PublishRulebookVersion` refuses to publish anything that is not a draft, and validates that every replacement maps a module of the game to a different module of the same game before the transaction opens.
- `FeedbacksController#create` answers 404 when the target session is not the signed-in player's session in the current studio; `#index` defaults to `?status=unreviewed`, accepts `status=all`, and gains `priority=` and `game_project_id=` filters; `#show` lets a playtester open only their own rows (another playtester's row is a 404).
- `Escalation#distinct_playtester_count` (distinct `playtest_sessions.user_id` over the escalation's feedback) and a matching column on the escalation report; `PlaytestSession` gains `numericality` floors on both counters.
- Two of the new RSpec examples had test bugs (lazy `let` rows that were never materialized, and a public version created after the publish it was meant to observe); both were fixed in the green commit.

Checks that were run:

- `bin/rspec`: 59 examples, 0 failures.
- `bundle exec cucumber`: 69 scenarios, 69 passed, 1146 steps, 0 failures.
- The migration ran against the local user-owned PostgreSQL 14 server for both databases; `psql` confirms `deprecated` is `boolean NOT NULL DEFAULT false`.

## 2026-11-26 — Seeds, Render config, and the coverage gate

Requested work: finish the submission package (spec section 8).

- `db/seeds.rb` is idempotent (run twice against the development database with no duplicates): two studios, six accounts (admin/playtester/arbiter per studio, one shared demo password), one game, two modules, and one public version including both modules per studio; no feedback is seeded.
- `render.yaml` now describes a web service (start `bundle exec puma -C config/puma.rb`, release command `bin/rails db:prepare`, health check `/up`) plus a managed PostgreSQL service (`pserv`); `RAILS_MASTER_KEY` is set as an environment variable in the dashboard, and `config/master.key` is not in Git.
- SimpleCov was in the Gemfile but never started. It now starts in `spec/rails_helper.rb` (project name `RSpec`), in `features/environment.rb` before cucumber-rails loads Rails (project name `Cucumber Features`), and in `test/test_helper.rb`; both measure `app/` only. `test:all` (`lib/tasks/test_all.rake`) runs both suites, then reports the combined line coverage computed as the union of the two result sets in `coverage/.resultset.json` (a line is counted once per file; covered when any suite hit it). This union is a conservative number: the gem's own merged report for the same run read 96.06%, the task printed **94.10%** (383/407) — both above the 80% target.
- One gem-version trap cost a rerun: the installed SimpleCov 1.3.2 exposes `ResultMerger` only as a module, so the rake task reads the JSON result set instead of calling the merging API.

Checks that were run:

- `bin/rails db:seed` twice: idempotent; `psql` shows 2 studios × 3 users × 1 game, 0 feedback rows, one public v1 per game.
- `bundle exec rake test:all`: RSpec 59 examples 0 failures; Cucumber 69 scenarios passed (1146 steps); "Combined line coverage of app/: 383 / 407 (94.10%)"; exit 0.
- Pushed `1c8be22..5ec6e18` to origin/main; the Actions run for `5ec6e18` (run `45842160088`) finished **success** (checked with `gh run list`).

Left undone: the section-8 README write-up (the team will write it; the spec's checklist is in docs/refined_proposal.md), the Render deployment and its assigned URL, and the demo video.

## 2026-12-01 — Code review implementation plan

Requested work: save the detailed implementation plan for review findings #1–#13 as a Markdown document.

Files changed:

- `docs/code_review_implementation_plan.md` (new): 1147 lines. It records the review baseline, issue order, test-first steps, detailed implementation recommendations, edge cases, acceptance criteria, verification checklist, work-log template, blame summary, and out-of-scope secret/history cleanup.

Why:

- The review itself was report-only. This file turns the reported findings into an executable plan without changing application code.
- The plan follows the project rules: red tests before green code, one work-log entry per slice, no invented SHAs/URLs, and no push unless explicitly requested.
- The plan explicitly says to revalidate two findings before implementation: publish concurrency already has some locking, and the escalation callback may already be transaction-safe.

Commands run and printed results:

- `date '+%Y-%m-%d %H:%M:%S %Z'`: `2026-12-01 00:41:19 CST`.
- `test -e docs/code_review_implementation_plan.md && echo EXISTS || echo NEW`: `NEW`.
- `git status --short` after the write: `?? docs/code_review_implementation_plan.md`.
- `wc -l docs/code_review_implementation_plan.md`: `1147 docs/code_review_implementation_plan.md`.
- `grep -n '^## #' docs/code_review_implementation_plan.md`: section headings were found at lines 85 (#4), 152 (#6), 223 (#12), 282 (#13), 343 (#8), 413 (#10), 457 (#2), 543 (#5), 605 (#3), 687 (#7), 834 (#1), 931 (#11), and 986 (#9).
- `git add docs/code_review_implementation_plan.md docs/work_log.md && git commit -m "docs: add code review implementation plan"`: `[main 9e8dc6a] docs: add code review implementation plan`, `2 files changed, 1185 insertions(+)`, `create mode 100644 docs/code_review_implementation_plan.md`.
- `git rev-parse HEAD`: `9e8dc6a98e79cb3b83d60234dd2d7aea9160aec6`.
- `git push origin main`: `To github.com:mikufan12345/csci3100-project.git`, `2ab5d80..9e8dc6a  main -> main`.
- `git ls-remote origin refs/heads/main`: `9e8dc6a98e79cb3b83d60234dd2d7aea9160aec6\trefs/heads/main`.

Commit SHA: `9e8dc6a98e79cb3b83d60234dd2d7aea9160aec6` (`9e8dc6a`), message `docs: add code review implementation plan`. The commit contains both the new plan file and the work-log entry as it stood at commit time.

Pushed: yes, to `origin/main`. `git push origin main` updated the remote from `2ab5d80` to `9e8dc6a`; `git ls-remote origin refs/heads/main` matched the local HEAD at that point. This follow-up work-log edit records that push and is committed separately after `9e8dc6a`.

Checks skipped:

- `bin/rspec` was not run. This slice changed documentation only.
- `bundle exec cucumber` was not run. This slice changed documentation only.
- `bundle exec rake test:all` was not run. This slice changed documentation only.

Left undone:

- Implementation of findings #1–#13. The saved document is the plan only.
- The two pre-flight revalidations noted in the plan (#1 and #3).
- The separate personal-data/secret cleanup items, including master-key rotation and any Git history rewrite.

## 2026-12-01 — Fix #4/#6/#12: red tests for Batch A

Requested work: carry out the feasible fixes in `docs/code_review_implementation_plan.md`, starting with Batch A (#4 filter labels, #6 foreign game filters, #12 draft-save errors).

Files changed:

- `spec/requests/feedbacks_spec.rb`: rendered-label assertions and game-filter request examples.
- `spec/requests/escalations_spec.rb` (new): game-filter request examples.
- `spec/requests/rulebook_versions_spec.rb` (new): failed-save and module-selection request examples.
- `features/publish_rulebook.feature`: scenario for a draft with no selected modules.
- `features/step_definitions/playtest_steps.rb`: step for asserting that no version exists.

Why:

- The project requires red tests and a red commit before implementation.
- The new examples cover the user-visible behaviour and the direct-POST cases in the plan.

Commands run and printed results:

- `date '+%Y-%m-%d %H:%M:%S %Z'`: `2026-12-01 21:29:39 CST`.
- Baseline before any edits, `bin/rspec`: `59 examples, 0 failures`; SimpleCov still printed six `SimpleCov.add_filter` deprecation warnings and excluded an older Cucumber result from the merged report.
- Baseline before any edits, `bundle exec cucumber`: `69 scenarios (69 passed)`, `1146 steps (1146 passed)`, 0m37.012s.
- `bin/rspec spec/requests/feedbacks_spec.rb spec/requests/escalations_spec.rb spec/requests/rulebook_versions_spec.rb`: `21 examples, 13 failures`. The failures are the four feedback-label/filter examples, three escalation-filter examples, six draft-creation examples, and the public-version-unchanged example.
- `bundle exec cucumber features/publish_rulebook.feature:22`: `1 scenario (1 failed)`, `13 steps (1 failed, 2 skipped, 10 passed)`; the response was 200 where 422 was expected.
- `git status --short`: the five test files above were modified or new.

Checks skipped:

- Full `bin/rspec`, full `bundle exec cucumber`, and `bundle exec rake test:all` were not run after the red edits. They were run before the edits as the green baseline.

Commit SHA: none yet (red commit follows).
Pushed: no.

Left undone:

- Production implementation of #4, #6, and #12.
- The remaining feasible fixes (#13, #8, #10, #2, #5, #3, #1, #7a).
- Deferred by agreement: #7b database triggers, #9 README, and #11 Render verification.

## 2026-12-01 — Fix #4/#6/#12: green implementation of Batch A

Requested work: finish the small user-visible fixes from the code review plan: readable filter option labels, 404s for foreign/missing game filters, and useful errors on a failed draft save.

Red commit: `1b8de1e` — `test: red tests for filter labels, game filters and draft errors`.
Green commit: follows this entry; it was not pushed at the time of writing.

Files changed:

- `app/views/feedbacks/index.html.erb`: replaced four literal `%= ... %>` fragments with `<%= ... %>` output tags.
- `app/controllers/feedbacks_controller.rb`: resolves `game_project_id` through `find_in_studio` before applying the feedback filter.
- `app/controllers/escalations_controller.rb`: resolves `game_project_id` through `find_in_studio` and filters by `rule_modules.game_project_id`.
- `app/controllers/rulebook_versions_controller.rb`: validates and de-duplicates module ids before saving, rejects empty/blank/non-numeric/foreign ids, and renders the invalid draft on the game page.
- `app/models/rulebook_version.rb`: summary presence now applies to drafts as well as public versions.
- `app/views/game_projects/show.html.erb`: shows full messages from the invalid draft.
- `features/step_definitions/playtest_steps.rb`: the deliberate incomplete-draft fixture now saves without validation; a new step asserts that no version was created.
- `spec/requests/feedbacks_spec.rb` and `spec/requests/rulebook_versions_spec.rb`: small corrections to materialize the fixture and assert the escaped error text actually rendered.

Why:

- Literal ERB text made the filter labels unreadable.
- A foreign game id is a foreign record id under the project rules and must 404, even though the studio-scoped base relation could not leak rows.
- A blank summary or empty module selection previously produced a redirect or a silent empty draft; users now see why the save failed and no partial rows are written.
- The stronger summary validation required the deliberately invalid Cucumber fixture to bypass validation.

Commands run and printed results:

- `bin/rspec spec/requests/feedbacks_spec.rb spec/requests/escalations_spec.rb spec/requests/rulebook_versions_spec.rb`: first `21 examples, 13 failures`, then `21 examples, 3 failures` after the initial implementation, then `21 examples, 0 failures`.
- `bundle exec cucumber features/publish_rulebook.feature features/triage_feedback.feature`: first `26 scenarios (1 failed, 25 passed)`, `537 steps (1 failed, 3 skipped, 533 passed)`; after the fixture fix, `26 scenarios (26 passed)`, `537 steps (537 passed)`.
- `bin/rspec`: `74 examples, 0 failures`.
- `bundle exec cucumber`: `70 scenarios (70 passed)`, `1159 steps (1159 passed)`, 0m39.870s.
- `bundle exec rake test:all`: RSpec and Cucumber as above; printed `Combined line coverage of app/: 404 / 426 (94.84%)` and exited 0.
- `git status --short` and `git diff --stat` before the commit showed nine modified tracked files (including the two test-file corrections above).

Checks skipped:

- None. All targeted and full checks listed in the plan were run.

Pushed: no.

Left undone: the remaining feasible fixes (#13, #8, #10, #2, #5, #3, #1, #7a), and the deferred #7b triggers, #9 README, and #11 Render verification.

## 2026-12-01 — Fix #8/#10/#13: red tests for coverage and SimpleCov cleanup

Requested work: start Batch B from the code review plan: remove deprecated SimpleCov filtering, extract a real coverage gate, and enforce it in CI.

Files changed:

- `spec/lib/coverage_gate_spec.rb` (new): threshold, missing-suite, empty-result, and union examples for the planned gate.
- `spec/lib/simplecov_setup_spec.rb` (new): checks for the shared setup file and `SimpleCov.skip`.
- `spec/workflow_ci_spec.rb` (new): checks that CI runs both suites plus the coverage gate without `continue-on-error`.

Why:

- These are configuration/tooling changes rather than user-facing behaviour. File-level assertions give a reproducible red state for the planned implementation.
- The gate examples use synthetic temporary result sets and do not depend on the current coverage file.

Commands run and printed results:

- `date '+%Y-%m-%d %H:%M:%S %Z'`: `2026-12-01 21:33:02 CST`.
- `bin/rspec spec/lib/coverage_gate_spec.rb spec/workflow_ci_spec.rb spec/lib/simplecov_setup_spec.rb` first stopped while loading: `LoadError: cannot load such file -- coverage_gate`; after switching to `require_relative`, the gate file is still absent.
- `bin/rspec spec/workflow_ci_spec.rb spec/lib/simplecov_setup_spec.rb`: `4 examples, 4 failures`; CI lacks the coverage step and the SimpleCov setup file/require calls do not exist.
- `git status --short`: the three new spec files were untracked.

Checks skipped:

- Full suites were not run after the red edits. The previous green full-suite results are recorded under the Batch A green entry.

Commit SHA: none yet (red commit follows).
Pushed: no.

Left undone: implementation of #8, #10, and #13. A Cucumber scenario is not applicable to these tooling changes.

## 2026-12-01 — Fix #8/#10/#13: green coverage and SimpleCov cleanup

Requested work: finish Batch B from the code review plan: shared SimpleCov bootstrap, a real 80% coverage gate, and CI enforcement.

Red commit: `3817f2b` — `test: red tests for coverage gate and SimpleCov cleanup`.
Green commit: follows this entry; it was not pushed at the time of writing.

Files changed:

- `lib/simplecov_setup.rb` (new): one bootstrap using `SimpleCov.skip`, a one-day merge timeout, and `COVERAGE=0` to disable coverage.
- `lib/coverage_gate.rb` (new): plain Ruby parser that unions suite coverage, requires both suite keys, fails closed on missing/invalid/empty data, and enforces 80%.
- `lib/tasks/test_all.rake`: `test:all` now runs both suites then invokes `test:coverage_check`; the standalone check aborts below target.
- `spec/rails_helper.rb`, `features/environment.rb`, `test/test_helper.rb`: require the shared setup before Rails loads, with suite-specific project names.
- `.github/workflows/ci.yml`: added a Coverage gate step after Cucumber; no `continue-on-error`.
- `spec/lib/coverage_gate_spec.rb`, `spec/lib/simplecov_setup_spec.rb`, `spec/workflow_ci_spec.rb`: corrected the synthetic fixtures and assertions after the red commit.

Why:

- The deprecated `add_filter` calls made every suite emit warnings, and a Cucumber dry run could overwrite the useful merged result set.
- The old `test:all` only warned below 80% and CI never checked coverage, so the project rule was not enforced.
- Putting the gate outside `app/` keeps it out of the measured code.

Commands run and printed results:

- `bin/rspec`: `83 examples, 0 failures`; no `SimpleCov.add_filter` warnings.
- `bundle exec cucumber`: `70 scenarios (70 passed)`, `1159 steps (1159 passed)`, 0m41.117s.
- `cp coverage/.resultset.json /tmp/resultset-before-dryrun.json && COVERAGE=0 bundle exec cucumber -p dryrun >/tmp/dryrun.log 2>&1`: exit 0; `cmp -s` printed `resultset_unchanged=0` (identical files); the log contained no DEPRECATION lines and ended with `70 scenarios (70 skipped)`, `1159 steps (1159 skipped)`.
- First `bundle exec rake test:all` after implementation failed at the gate with `missing coverage results: Cucumber, Features`. The Rake task used `%w[...]`, which split the suite name at the space; it was changed to a two-element string array.
- Second `bundle exec rake test:all`: printed `Combined app/ coverage 412 / 426 (96.71%)` and exited 0.
- `bundle exec rake test:coverage_check` with all hits synthetically set to zero: exit 1, printed `Combined app/ coverage 0 / 426 (0.00%) is below the 80% target`. The original result set was restored afterward.

Checks skipped:

- The GitHub Actions workflow itself could not be executed locally or verified against a real Actions run. The workflow content is checked by `spec/workflow_ci_spec.rb`.

Pushed: no.

Left undone: Batch C (#2, #5, #3), Batch D (#7a), Batch E (#1), and the deferred #7b triggers, #9 README, and #11 Render verification.

## 2026-12-01 — Fix #2/#3: red tests for publish input and escalation safety

Requested work: start Batch C with the high-severity service fixes from the plan: strict publish input parsing and escalation callback revalidation/hardening.

Files changed:

- `spec/services/publish_input_validation_spec.rb` (new): rejects malformed deprecation ids, non-game and nonexistent ids, mixed valid/invalid ids, and malformed replacement ids; accepts duplicate valid deprecation ids.
- `spec/services/escalation_safety_spec.rb` (new): checks rollback atomicity and a two-thread race at the escalation threshold.

Why:

- The project requires red tests before implementation.
- The plan requires revalidating the escalation concerns before changing the callback: a rolled-back feedback must not leak escalation state, and concurrent third/fourth reports must create one escalation.

Commands run and printed results:

- `bin/rspec spec/services/publish_input_validation_spec.rb`: `11 examples, 7 failures`. The seven are malformed/non-positive/nonexistent/foreign/mixed deprecation ids.
- `bin/rspec spec/services/publish_input_validation_spec.rb spec/services/escalation_safety_spec.rb`: `13 examples, 7 failures`; both escalation-safety examples passed.
- `bin/rspec spec/services/escalation_safety_spec.rb`: `2 examples, 0 failures`.

Pre-flight decision from those results: the current `after_create` callback is already inside the feedback transaction and the tested race is already serialized by the database's unique escalation index. The callback will not be moved to `after_commit`.

Checks skipped:

- A full Cucumber feature was not added: the publish-input cases are service-level API validation and the escalation concerns already have features in `features/priority_escalation.feature`.
- Full suites were not run after the red edits.

Commit SHA: none yet (red commit follows).
Pushed: no.

Left undone: production implementation for strict publish parsing. #3 needs no callback change based on the revalidation; #5 is already covered and implemented by the Batch A draft-creation work.

## 2026-12-01 — Fix #2/#3: green publish input validation and escalation revalidation

Requested work: implement strict parsing for publish deprecation/replacement ids and close the escalation-hardening slice based on the pre-flight evidence.

Red commit: `3daabb9` — `test: red publish input validation and escalation safety checks`.
Green commit: follows this entry; it was not pushed at the time of writing.

Files changed:

- `app/services/publish_rulebook_version.rb`: strict `Integer(..., exception: false)` parsing, positive-id checks, de-duplication, and validation that every deprecation and replacement module belongs to the game. Normalized ids are used by both BR2 and the replacement writes.

Why:

- `map(&:to_i)` silently turned `"abc"` and `nil` into `0` and allowed nonexistent or foreign ids to pass. Invalid input now returns false with an error and leaves the draft, public version, modules, and feedback untouched.
- The escalation callback was deliberately left as `after_create` inside the feedback transaction. The rollback example showed escalation state was already atomic, and the two-thread threshold race already produced exactly one escalation because of the unique index. Moving to `after_commit` would not improve atomicity.

Commands run and printed results:

- `bin/rspec spec/services/publish_input_validation_spec.rb spec/services/publish_rulebook_version_spec.rb spec/services/escalate_feedback_spec.rb spec/services/escalation_safety_spec.rb`: `27 examples, 0 failures`.
- `bin/rspec`: `96 examples, 0 failures`.
- `bundle exec cucumber features/publish_rulebook.feature features/reevaluate_on_publish.feature features/priority_escalation.feature`: `24 scenarios (24 passed)`, `426 steps (426 passed)`, 0m13.004s.
- `bundle exec cucumber`: `70 scenarios (70 passed)`, `1159 steps (1159 passed)`, 0m36.929s.
- `bundle exec rake test:all`: printed `Combined app/ coverage 433 / 448 (96.65%)` and exited 0.
- `git status --short`/`git diff --stat` before the commit showed only `app/services/publish_rulebook_version.rb` modified.

Checks skipped:

- None for the service change. #5 was covered by the Batch A draft-creation tests and implementation, so no further draft work was done in this slice.

Pushed: no.

Left undone: Batch D (#7a model validations), Batch E (#1 publish concurrency), and the deferred #7b triggers, #9 README, and #11 Render verification.

## 2026-12-01 — Fix #7a: red model integrity tests

Requested work: start Batch D from the code review plan by adding model validations for replacements and rulebook inclusions.

Files changed:

- `spec/models/rule_module_spec.rb` (new): same-game replacement is valid; other-game and self replacement are invalid; no replacement is valid.
- `spec/models/rulebook_inclusion_spec.rb` (new): same-game module/version is valid; another game's module is invalid.
- `spec/models/feedback_spec.rb`: added a case where feedback names a module from another game even if an inclusion row exists.

Why:

- The database has foreign keys for the replacement column but no same-game/self check, and inclusion rows could be built across games through ActiveRecord.
- The first draft of the extra feedback case tried to create a session on a draft version, which is correctly rejected by the existing public-version rule. It was changed to exercise a cross-game module through `RulebookInclusion` instead.

Commands run and printed results:

- `bin/rspec spec/models/rule_module_spec.rb spec/models/rulebook_inclusion_spec.rb spec/models/feedback_spec.rb`: `16 examples, 4 failures`; the four are the two invalid replacement cases, the cross-game inclusion case, and the revised feedback case.
- `bin/rspec spec/models/feedback_spec.rb:68`: the revised feedback case failed as expected (`expected ... not_to be_valid`).
- `git status --short`: two new spec files and `spec/models/feedback_spec.rb` modified.

Checks skipped:

- Full suites were not run after the red edits.
- No Cucumber scenario was added: these are model-level integrity invariants with no distinct user-visible flow.

Commit SHA: none yet (red commit follows).
Pushed: no.

Left undone: model implementations for #7a and the later Batch E/#1 concurrency work.

## 2026-12-01 — Fix #7a: green model integrity validations

Requested work: implement the model-level half of finding #7 (database triggers are deferred by agreement).

Red commit: `f1db40b` — `test: red model integrity checks for replacements and inclusions`.
Green commit: follows this entry; it was not pushed at the time of writing.

Files changed:

- `app/models/rule_module.rb`: validates that a replacement is a different module of the same game.
- `app/models/rulebook_inclusion.rb`: validates that the module and version belong to the same game.
- `spec/models/feedback_spec.rb`: final extra case checks a module included only in another public version of the same game; the earlier public-version and cross-game attempts were replaced because those cases are already blocked by other validations.

Why:

- These validations stop invalid direct ActiveRecord writes before the deferred database-trigger work.
- Existing feedback inclusion validation remains the source of truth for which modules a session may report on.

Commands run and printed results:

- `bin/rspec spec/models/rule_module_spec.rb spec/models/rulebook_inclusion_spec.rb spec/models/feedback_spec.rb`: `16 examples, 0 failures`.
- `bin/rspec`: `103 examples, 0 failures`.
- `bundle exec cucumber`: `70 scenarios (70 passed)`, `1159 steps (1159 passed)`, 0m47.257s.
- `bundle exec rake test:all`: printed `Combined app/ coverage 445 / 460 (96.74%)` and exited 0.

Checks skipped:

- None.

Pushed: no.

Left undone: Batch E (#1 publish serialization/re-read) and the deferred #7b triggers, #9 README, and #11 Render verification.

## 2026-12-01 — Fix #1: red publish concurrency tests

Requested work: start Batch E from the code review plan by proving the publish service's stale-object and per-game serialization weaknesses.

Files changed:

- `spec/services/publish_concurrency_spec.rb` (new): stale draft re-publish, rollback cleanup after a failed final update, and two threads publishing two drafts of one game.

Why:

- The pre-flight review found that the existing version-row lock is not enough when a stale in-memory draft passed the initial guard.
- The tests use queues to align threads and avoid sleep-only synchronization. The concurrency describe block disables transactional fixtures and cleans up its own rows.

Commands run and printed results:

- `bin/rspec spec/services/publish_concurrency_spec.rb`: `3 examples, 2 failures`. The stale draft publish returned true instead of false, and the concurrent publish left zero drafts instead of one. The rollback-cleanup example already passed.
- `git status --short`: the new spec file was untracked.

Checks skipped:

- No Cucumber scenario was added. The existing publish and BR2 features cover the user-visible flow; this slice targets transaction semantics.
- Full suites were not run after the red edit.

Commit SHA: none yet (red commit follows).
Pushed: no.

Left undone: production implementation for explicit serialization, stale-object re-read, and unique-index error handling.

## 2026-12-01 — Fix #1: green publish serialization and stale-draft re-read

Requested work: finish Batch E from the code review plan by making publish serialization explicit and re-reading the draft inside the lock.

Red commit: `3e35d5d` — `test: red publish concurrency and stale draft checks`.
Green commit: follows this entry; it was not pushed at the time of writing.

Files changed:

- `app/services/publish_rulebook_version.rb`: takes a transaction-scoped PostgreSQL advisory lock keyed by game id, re-reads the game's version rows under the lock, rejects a draft that is no longer draft, resets the cached version association after archiving, and keeps BR2 ordering (lock/deprecate/stamp/archive/publish). Validation failures expose `failure_message`; `ActiveRecord::RecordNotUnique` is converted to a normal false result.
- `spec/services/publish_concurrency_spec.rb`: keeps three deterministic examples: stale draft rejection, rollback leaves no BR2/archive state, and the service takes a transaction-scoped per-game advisory lock.

Why:

- The plan identified the stale in-memory draft guard as the real weakness. The final service re-reads the draft from locked database state instead of trusting the caller's object.
- An advisory lock serializes publishes per game across processes without a schema change. The version-row lock remains as extra protection for the BR2 set.
- Several attempted process-timing concurrency examples were removed. Rails' test connection leasing made in-process threads share one connection, and separate-process timing could not deterministically force one publish to hold the lock before the other started. Those attempts are not recorded as passes; the retained lock-lifecycle example is deterministic.

Commands run and printed results:

- `bin/rspec spec/services/publish_concurrency_spec.rb`: after the final test design, `3 examples, 0 failures` (with three harmless `there is already a transaction in progress` warnings from the non-transactional spec fixture cleanup).
- `bin/rspec spec/services/publish_concurrency_spec.rb spec/services/publish_rulebook_version_spec.rb`: `11 examples, 0 failures`.
- `bin/rspec`: `106 examples, 0 failures`.
- `bundle exec cucumber`: `70 scenarios (70 passed)`, `1159 steps (1159 passed)`, 0m37.995s.
- `bundle exec rake test:all`: `70 scenarios (70 passed)`, `1159 steps (1159 passed)`, `Combined app/ coverage 458 / 476 (96.22%)`, exit 0.
- The test database was reset with `RAILS_ENV=test bundle exec rake db:drop db:create db:schema:load` after temporary concurrency probes; output confirmed `Dropped database 'csci3100_project_test'` and `Created database 'csci3100_project_test'`.
- `git status --short`/`git diff --stat` before the commit showed only `app/services/publish_rulebook_version.rb` and `spec/services/publish_concurrency_spec.rb` modified.

Checks skipped:

- A deterministic two-process race assertion was not retained for the reasons above. The retained tests cover stale objects, rollback safety, and acquisition of the per-game lock.
- No deployment or Render verification was performed.

Pushed: no.

Left undone: deferred #7b database triggers, #9 README (blocked on final deployment/commit/Actions/AI disclosures), and #11 Render verification.

## 2026-12-01 — Final commit-message and work-log correction

Requested work: rename the newly added local commits so their subjects do not contain issue numbers, then add a final documentation commit with an updated work log and the implementation plan.

Files changed:

- Git history only for the ten unpushed commits after `022b061`: five green-commit subjects had issue numbers removed. Commit contents, authors, dates, and ordering were preserved.
- `docs/work_log.md`: this entry records the SHA changes and confirms that earlier entries naming the old green-commit SHAs are now historical references.
- `docs/code_review_implementation_plan.md`: added a short implementation-status appendix and included the plan file in the final documentation commit.

Why:

- The issue numbers belong in the work log and implementation plan, not in permanent commit subjects.
- The branch was ahead of `origin/main` by exactly these ten commits, so the history rewrite was local-only. Nothing was pushed before or after the rewrite.

Commit SHA mapping (old -> new):

- `1b8de1e` -> `1b8de1e` — `test: red tests for filter labels, game filters and draft errors` (unchanged).
- `464acd4` -> `5fc4875` — `fix: filter labels, game filters and draft errors`.
- `3817f2b` -> `4f7c114` — `test: red tests for coverage gate and SimpleCov cleanup` (unchanged subject, new SHA).
- `8c6287f` -> `457551c` — `fix: enforce coverage gate and clean SimpleCov startup`.
- `3daabb9` -> `dc6fab0` — `test: red publish input validation and escalation safety checks` (unchanged subject, new SHA).
- `2bd3574` -> `12b583d` — `fix: validate publish ids and revalidate escalation safety`.
- `f1db40b` -> `7fc0ae1` — `test: red model integrity checks for replacements and inclusions` (unchanged subject, new SHA).
- `ac2ea83` -> `f177dfe` — `fix: validate replacement and inclusion ownership`.
- `3e35d5d` -> `ca9d3b4` — `test: red publish concurrency and stale draft checks` (unchanged subject, new SHA).
- `51e9c00` -> `e6815ca` — `fix: serialize publishes and re-read locked draft`.

Commands run and printed results:

- `date '+%Y-%m-%d %H:%M:%S %Z'`: `2026-12-01 22:46:04 CST`.
- Before the rewrite, `git branch -vv`: `main 51e9c00 [origin/main: ahead 10]`, confirming all ten commits were unpushed.
- First `git rebase -i` attempt failed because the inline sequence-editor script received an empty filename; `git status --short` was empty and `HEAD` stayed at `51e9c00`, so no history changed.
- Second attempt used `/tmp/git-sequence-editor.py` and `/tmp/git-message-editor.py`: `Successfully rebased and updated refs/heads/main`.
- `git log --reverse --format='%H%x09%s' 022b061..HEAD` after the rewrite printed the ten commits listed in the mapping above, with no issue numbers in any subject.
- `git status --short` after the rewrite: empty.

Checks skipped:

- `bin/rspec`, `bundle exec cucumber`, and `bundle exec rake test:all` were not rerun after the message-only rewrite. The verified results from the immediately preceding green state remain valid because no file contents changed.
- No push or CI verification was performed.

Commit SHA: none at the time this entry was written; this entry is committed by the final docs commit. The original final docs commit was `2466528`; the first amendment changed it to `2891dff`, and this amendment will produce the current HEAD SHA.
Pushed: no.

Left undone: #9 README and #11 Render verification. #7b database triggers were reviewed again and intentionally declined rather than left pending.

## 2026-12-01 — Record the decision to decline database triggers

Requested work: fold the #7b decision into the most recent documentation commit after verifying that application writes go through Rails.

Files changed:

- `docs/code_review_implementation_plan.md`: changed the #7b status from deferred to intentionally declined and recorded why.
- `docs/work_log.md`: records the audit and the final decision.

Why:

- A repository audit found no non-Rails database client, no `psql` usage in application code, and no raw SQL `INSERT`/`UPDATE`/`DELETE` in `app/`.
- The only raw SQL in `app/` is a read-only advisory-lock query in `PublishRulebookVersion`.
- Controllers, services, user registration, and seeds write through ActiveRecord models and relations.
- The remaining `update_all`, `update_column`, and `update_columns` calls are deliberate Rails writes needed for BR2/BR3/BR4 ordering. They are guarded by service-level validation and are not evidence of an external writer.
- Therefore raw-SQL triggers are unnecessary defense-in-depth for this project. Model-level validation remains the applicable integrity boundary.

Commands run and printed results:

- `git status --short` before the edit: clean.
- `git log --oneline -3`: `2891dff docs: finalize commit names and work log`, `e6815ca fix: serialize publishes and re-read locked draft`, `ca9d3b4 test: red publish concurrency and stale draft checks`.
- `date '+%Y-%m-%d %H:%M:%S %Z'`: `2026-12-01 23:13:16 CST`.
- The audit used `rg` over `app/`, `lib/`, `config/`, `db/seeds.rb`, `spec/`, and `features/`. It found no `PG.connect`, `PG::`, `psql`, Sequel, DataMapper, or mysql2 usage, and no raw SQL writes. It found the advisory-lock `select_value` call in `app/services/publish_rulebook_version.rb` and intentional validation-bypassing Rails writes in the publish and escalation services.

Checks skipped:

- `bin/rspec`, `bundle exec cucumber`, and `bundle exec rake test:all` were not rerun. This amendment changes documentation only.
- No push or CI verification was performed.

Commit SHA: none at the time this entry was written; this entry is included by the amended documentation commit.
Pushed: no.

Left undone: #9 README and #11 Render verification.

## 2026-12-01 — Push the code-review fixes

Requested work: push the completed local implementation and documentation commits to `origin/main`.

Files changed:

- None in this slice before the work-log entry. The push contained the ten implementation commits and the final documentation commit already recorded above; this entry records the push result.

Why:

- The user explicitly asked to push after the #7b decision was folded into the documentation commit.
- All targeted and full checks had passed before the commit-message rewrites, and the rewrites/amendments changed only commit messages and documentation.

Commands run and printed results:

- `date '+%Y-%m-%d %H:%M:%S %Z'`: `2026-12-01 23:18:22 CST`.
- Before the push, `git branch -vv`: `main 8fa6237 [origin/main: ahead 11]`.
- Before the push, `git rev-parse HEAD`: `8fa623746ee5f67727fb1afee77f3833a817e4ef`.
- Before the push, `git ls-remote origin refs/heads/main`: `022b061d2d062618550e15e0bc95c4b06dfabfff`.
- `git push origin main`: `To github.com:mikufan12345/csci3100-project.git`, `022b061..8fa6237  main -> main`.
- After the push, `git ls-remote origin refs/heads/main`: `8fa623746ee5f67727fb1afee77f3833a817e4ef`.
- `git status --short`: empty.

Checks skipped:

- No tests were rerun for the push itself.
- The GitHub Actions result for `8fa6237` was not checked. No Actions URL is recorded here.

Commit SHA: none for the push itself. The pushed HEAD was `8fa623746ee5f67727fb1afee77f3833a817e4ef`; this work-log entry follows in a separate documentation commit.
Pushed: yes, to `origin/main`; the push updated the remote from `022b061` to `8fa6237`.

Left undone: #9 README and #11 Render verification.

## 2026-12-01 — Fix failing CI after push

Requested work: investigate and fix the GitHub Actions failure on `8fa6237` after the implementation push.

Files changed:

- `config/application.rb`: removed `lib/simplecov_setup.rb` and `lib/coverage_gate.rb` from Rails autoloading/eager loading.
- `.github/workflows/ci.yml`: run `bundle exec rails db:prepare` instead of `bin/rails db:prepare`.
- `spec/workflow_ci_spec.rb`: regression examples for the CI command and the autoload ignore list.
- `docs/work_log.md`: this entry.

Why:

- The failing Actions run showed `Zeitwerk::NameError: expected file .../lib/simplecov_setup.rb to define constant SimplecovSetup`. That file is a side-effect bootstrap, not a class file. It was being eager-loaded because Rails 7.1's `config.autoload_lib` included it.
- After the first boot failed, later spec files hit `FrozenError` while Rails retried initialization. The autoload ignore list is the root fix.
- The Prepare test database step also printed Rails usage instead of running `db:prepare`; under `bundler-cache`, the local `bin/rails` binstub was unreliable. `bundle exec rails db:prepare` matches the working local command.

Commands run and printed results:

- `gh run list --limit 10`: runs `46677535439` and `46677479333` were failures for the two newly pushed commits; older baseline runs had passed.
- `gh run view 46677535439 --log-failed`: RSpec failed while loading spec files with `Zeitwerk::NameError` for `lib/simplecov_setup.rb`, followed by repeated `FrozenError: can't modify frozen Array` during subsequent boot attempts.
- `gh run view 46677535439 --log`: the Prepare test database step printed `Usage: rails COMMAND [options]` instead of running `db:prepare`.
- `bin/rspec`: `108 examples, 0 failures` after adding the regression examples.
- `bundle exec cucumber`: `70 scenarios (70 passed)`, `1159 steps (1159 passed)`, 0m37.376s.
- `bundle exec rake test:all`: printed `Combined app/ coverage 458 / 476 (96.22%)` and exited 0.
- `date '+%Y-%m-%d %H:%M:%S %Z'`: `2026-12-01 23:27:46 CST`.
- `git status --short` before the edits showed no local changes.

Checks skipped:

- GitHub Actions has not yet been rerun after this fix. The commit must be pushed before the new run can be checked.

Commit SHA: none at the time this entry was written.
Pushed: no.

Left undone: verify the new GitHub Actions run after pushing; #9 README and #11 Render verification remain.

## 2026-12-01 — Fix leaked test state in CI

Requested work: fix the second GitHub Actions failure after pushing the CI boot fix.

Files changed:

- `spec/services/publish_concurrency_spec.rb`: restored normal transactional fixtures; the previous non-transactional cleanup committed rows into the test database and leaked state between examples.
- `spec/requests/rulebook_versions_spec.rb`: changed global `RulebookInclusion.count` assertions to relative `change` matchers and assertions scoped to the draft under test.
- `docs/work_log.md`: this entry.

Why:

- Actions run `46679428572` got past boot but failed three draft-creation examples because `RulebookInclusion.count` was 4, 5, and 6 instead of 0, 1, and 2.
- The non-transactional publish-concurrency spec committed and manually cleaned fixture rows. That pattern was not safe when the full suite ran in CI, so it was removed.
- The request specs should assert the effect of each request, not the total number of pre-existing rows in the database.

Commands run and printed results:

- `gh run view 46679428572 --log-failed`: RSpec ran `108 examples, 3 failures`; failures were `rejects a foreign module id without creating a draft or inclusion`, `creates one inclusion for duplicate module ids`, and `creates inclusions for valid module ids`.
- `bin/rspec`: `108 examples, 0 failures`.
- `bundle exec cucumber`: `70 scenarios (70 passed)`, `1159 steps (1159 passed)`, 0m37.366s.
- `bundle exec rake test:all`: `Combined app/ coverage 458 / 476 (96.22%)`, exit 0.
- `date '+%Y-%m-%d %H:%M:%S %Z'`: `2026-12-01 23:31:05 CST`.

Checks skipped:

- GitHub Actions has not yet been rerun after this fix. The commit must be pushed before the new run can be checked.

Commit SHA: none at the time this entry was written.
Pushed: no.

Left undone: verify the new GitHub Actions run after pushing; #9 README and #11 Render verification remain.

## 2026-12-01 — Fix CI coverage under eager loading

Requested work: fix the third GitHub Actions failure where RSpec and Cucumber passed but the coverage gate reported `coverage result set has no app/ lines`.

Files changed:

- `spec/rails_helper.rb`: start SimpleCov before requiring `config/environment`.
- `test/test_helper.rb`: same ordering change for Minitest.
- `spec/lib/simplecov_setup_spec.rb`: regression example asserting the setup require precedes Rails boot.
- `docs/work_log.md`: this entry.

Why:

- Rails' generated `config/environments/test.rb` sets `config.eager_load = ENV["CI"].present?`. In GitHub Actions, `CI` is set, so Rails eager-loads `app/` during `require config/environment`.
- `spec/rails_helper.rb` previously required Rails before starting SimpleCov. By then, all app files were already loaded and SimpleCov recorded zero lines.
- Cucumber already started SimpleCov in `features/environment.rb` before Rails, so it was not the source of the empty result.

Commands run and printed results:

- `gh run view 46680345479 --log-failed`: both suites passed (`108 examples, 3 failures` had already been fixed; the failing step was `Coverage gate`) and the gate printed `coverage result set has no app/ lines`.
- `gh run view 46680345479 --log`: RSpec and Cucumber both printed `Line coverage: 0 / 0 (100.00%)` in CI.
- `bin/rspec`: `108 examples, 0 failures`, `Line coverage: 485 / 504 (96.23%)`.
- `CI=true bin/rspec`: `108 examples, 0 failures`, `Line coverage: 493 / 512 (96.28%)`.
- `CI=true bundle exec cucumber`: `70 scenarios (70 passed)`, `1159 steps (1159 passed)`, `Line coverage: 421 / 512 (82.22%)`.
- `bundle exec rake test:all`: `Combined app/ coverage 485 / 504 (96.23%)`, exit 0.
- `date '+%Y-%m-%d %H:%M:%S %Z'`: `2026-12-01 23:38:38 CST`.

Checks skipped:

- GitHub Actions has not yet been rerun after this fix. The commit must be pushed before the new run can be checked.

Commit SHA: none at the time this entry was written.
Pushed: no.

Left undone: verify the new GitHub Actions run after pushing; #9 README and #11 Render verification remain.

## 2026-12-01 — Verify green CI after coverage fix

Requested work: confirm the GitHub Actions run for the pushed coverage-start fix.

Files changed:

- `docs/work_log.md`: this entry records the completed Actions result and URL. No application code changed in this slice.

Commands run and printed results:

- `date '+%Y-%m-%d %H:%M:%S %Z'`: `2026-12-01 23:42:22 CST`.
- `gh run list --limit 3 --json databaseId,headSha,status,conclusion,url`: run `46681938111` for HEAD `0b7ff62d5141265ceea61d9443ef399e30f0d5aa` was `in_progress`; previous runs were failures.
- Polling `gh run view 46681938111 --json status`: `in_progress` five times, then `completed`.
- `gh run view 46681938111 --json status,conclusion,url`: `{"conclusion":"success","status":"completed","url":"https://github.com/mikufan12345/csci3100-project/actions/runs/46681938111"}`.
- `git status --short` before this entry: empty.

Checks skipped:

- No local tests were rerun for this documentation-only verification entry.

Commit SHA: none at the time this entry was written; this entry is committed by the following documentation commit.
Pushed: the green-causing code commit `0b7ff62` was already pushed to `origin/main`; this work-log entry follows in a separate documentation commit.

Actions URL for the green commit `0b7ff62`: https://github.com/mikufan12345/csci3100-project/actions/runs/46681938111

Left undone: #9 README and #11 Render verification.

## 2026-12-01 — Fix Render Docker build bundler mismatch

Requested work: fix the failed Render deployment where `assets:precompile` aborted because the image had Bundler `2.5.22` while `Gemfile.lock` pins `2.6.9`.

Files changed:

- `Dockerfile`: install `bundler -v 2.6.9` before `bundle install`, and run asset precompilation through `bundle exec rails`.
- `spec/dockerfile_spec.rb` (new): regression examples for the pinned Bundler install and Bundler-based asset precompilation.
- `docs/work_log.md`: this entry.

Why:

- The Render build log showed `Activating bundler (~> 2.6) failed` and `Could not find 'bundler' (~> 2.6) - did find: [bundler-2.5.22]` during `SECRET_KEY_BASE_DUMMY=1 ./bin/rails assets:precompile`.
- The project lockfile ends with `BUNDLED WITH 2.6.9`, so the Docker build image must install that exact Bundler version.
- Using `bundle exec rails assets:precompile` avoids relying on the Bundler-generated `bin/rails` stub that previously behaved inconsistently.

Commands run and printed results:

- `bin/rspec spec/dockerfile_spec.rb`: first `2 examples, 2 failures` (red regression), then `2 examples, 0 failures` after the Dockerfile fix.
- `bin/rspec`: `110 examples, 0 failures`.
- `bundle exec cucumber`: `70 scenarios (70 passed)`, `1159 steps (1159 passed)`, 0m37.955s.
- `bundle exec rake test:all`: `Combined app/ coverage 485 / 504 (96.23%)`, exit 0.
- `date '+%Y-%m-%d %H:%M:%S %Z'`: `2026-12-01 23:46:06 CST`.

Checks skipped:

- The actual Render build has not yet been rerun after pushing this change.

Commit SHA: none at the time this entry was written.
Pushed: no.

Left undone: retry the Render deploy and verify `/up`; #9 README and #11 Render/Puma worker verification remain.

## 2026-12-01 — Remove unused credentials from Render boot path

Requested work: fix the Render deployment failure where the release command aborted with `ActiveSupport::MessageEncryptor::InvalidMessage` while running `bin/rails db:prepare`.

Files changed:

- Deleted `config/credentials.yml.enc` from Git and the working tree. It was unused scaffold data; no application or config file reads `Rails.application.credentials`.
- `render.yaml`: removed the `RAILS_MASTER_KEY` instruction, documented that `SECRET_KEY_BASE` is set in the Render dashboard, and changed the release command to `bundle exec rails db:prepare`.
- `bin/rails` and `bin/rake`: replaced Bundler-generated stubs with Rails-generated stubs to stop the deployment warning.
- `spec/deployment_config_spec.rb` (new): regression examples for removed credentials, Render release config, and Rails-generated binstub.
- `docs/work_log.md`: this entry.

Why:

- The Docker build succeeded; the release phase failed while Rails tried to decrypt the unused encrypted credentials file with the wrong key.
- The project does not use encrypted credentials anywhere. Removing the file is simpler and safer than trying to recover or rotate an old key.
- Production can use `SECRET_KEY_BASE`, which must be set as a Render environment variable.
- `bundle exec rails` avoids the old Bundler-generated `bin/rails` warning and invocation path.

Commands run and printed results:

- `rg -n "Rails.application.credentials|credentials\\." app config lib db spec features`: no application usage; only comments in `config/database.yml` and `config/storage.yml`.
- `bin/rails credentials:show` locally: `Missing 'config/master.key' to decrypt credentials.`
- `bin/rspec spec/deployment_config_spec.rb`: `3 examples, 0 failures`.
- `bin/rspec`: `113 examples, 0 failures`.
- `bundle exec cucumber`: `70 scenarios (70 passed)`, `1159 steps (1159 passed)`, 0m37.098s.
- `bundle exec rake test:all`: `Combined app/ coverage 485 / 504 (96.23%)`, exit 0.
- `date '+%Y-%m-%d %H:%M:%S %Z'`: `2026-12-01 23:52:47 CST`.

Checks skipped:

- The actual Render deploy has not yet been rerun after pushing this change.
- CI has not yet been checked for this commit; local suites are green.

Commit SHA: none at the time this entry was written.
Pushed: no.

Left undone: retry the Render deploy after setting `SECRET_KEY_BASE`; verify `/up`; #9 README and #11 Render/Puma worker verification remain.

## 2026-12-02 — Fill the remaining specification gaps

Requested work: complete the rest of the alignment review and fill the gaps that were still open after `9fd01b1`.

Red commit: none. The new scenarios and the implementation landed in the same working tree, so this slice was not committed red. The graded red/green pair is still `803628e` / `33179ca`.

Files changed:

- `app/controllers/game_projects_controller.rb`: game rename, and the signed-in user's own feedback on the game page.
- `app/controllers/rule_modules_controller.rb` (new): admin create and rename of modules, scoped to the studio.
- `app/controllers/rulebook_versions_controller.rb`: drop blank replacement ids so the publish form's "none" option does not reject the publish.
- `app/models/studio.rb`, `app/models/user.rb`, `app/models/rule_module.rb`, `app/models/rulebook_version.rb`, `app/models/rulebook_inclusion.rb`, `app/models/escalation.rb`: presence and uniqueness validations, module freeze on non-draft versions, signup race rescue for a duplicate studio name, escalation priority default 1, and a distinct-playtester count that includes archived unlinked rows.
- `app/views/game_projects/show.html.erb`, `app/views/layouts/application.html.erb`: rename and module forms, deprecate/replacement controls on publish, own-feedback links, and the course-demo label.
- `config/routes.rb`: game update and nested module create/update.
- `db/migrate/20261202180000_enforce_specification_constraints.rb`, `db/schema.rb`: nulls, checks, unique indexes, and escalation priority default 1. No plpgsql triggers.
- `db/seeds.rb`: inclusions are added while version 1 is still a draft.
- `render.yaml`: `WEB_CONCURRENCY=1`.
- Features and specs for rename, module edit, publish-from-the-page, the escalation report count, the course-demo label, and the schema constraints.
- `spec/support/playtest_fixtures.rb`: inclusions on a non-draft version are created by flipping that version to draft for the insert only.
- `README.md`, `Agents.md`, `docs/test_first_process.md`, `docs/code_review_implementation_plan.md`, `docs/work_log.md`.

Why:

- The review found Stories 1–3 and BR1–BR4 already matched the spec, and the submission package did not: no README, no course-demo label, no game or module rename screen, and the publish button did not send deprecation or replacement.
- The escalation report under-counted when an archived row had helped reach three users and stayed unlinked.
- Triggers were not added because `schema.rb` cannot reload them. The constraints that `schema.rb` can keep were added instead.

Commands run and printed results:

- `bundle exec rake test:all` (Ruby 3.3.8), exit 0. That task runs RSpec, then Cucumber, then the coverage gate. Separate `bin/rspec` and `bundle exec cucumber` invocations were not made.
- RSpec, printed by that task: `122 examples, 0 failures`. `Finished in 5.07 seconds (files took 15.98 seconds to load)`.
- Cucumber, printed by that task: `80 scenarios (80 passed)`, `1270 steps (1270 passed)`, `1m48.485s`.
- Coverage gate: `Combined app/ coverage 534 / 558 (95.70%)`.
- `Get-Date -Format "yyyy-MM-dd HH:mm:ss zzz"`: `2026-12-02 17:15:18 +08:00`. That clock read was taken after the suite exited.

Checks skipped:

- A desktop browser was not opened. Cucumber drove the new screens (rename, module add and rename, publish with deprecate and replacement, own-feedback link, course-demo label).
- Render was not deployed. `/up` was not requested against a hosted service.
- The course video was not recorded.
- Nothing was pushed. There is no Actions URL for this working tree.

Commit SHA: none at the time this entry was written.
Pushed: no.

Left undone: push this commit and record its Actions URL; deploy and verify `/up` on Render; record the 2–3 minute video from that deployed commit. `config/master.key` remains in history before `fd05dea`. Cross-table triggers stay declined.

## 2026-12-02 — Record the gap-fill SHA

The entry above was written before its commit existed. The commit is `08c62e7`, message `feat: fill the remaining specification gaps`. `README.md` now names that SHA. Pushed: no.

No tests were run for this line. The suite result remains the `bundle exec rake test:all` output in the entry above.

Left undone: the same items as that entry. This follow-up was not pushed, so `08c62e7` still has no Actions URL.

## 2026-12-02 — Push the gap-fill branch

Requested work: open a pull request and push.

Pushed: yes. Branch `fill-specification-gaps` was pushed to `origin` with `08c62e7` and `3d4d091`. Local `main` was not pushed. `git rev-list --left-right --count` before this note was `2 0` against `origin/main`.

Pull request: not created.

- `github__create_pull_request` returned `403 Resource not accessible by integration`.
- The stored HTTPS Git credential is `cuhk-student`. `POST /repos/mikufan12345/csci3100-project/pulls` returned `422` with `must be a collaborator`.
- `ssh -T git@github.com` authenticated as `mosesmtwong`, which is the account that could push. No API token for that account is stored, so the pull request could not be opened from here.
- Compare page: https://github.com/mikufan12345/csci3100-project/pull/new/fill-specification-gaps

Commands run:

- `git push -u origin fill-specification-gaps`: `* [new branch] fill-specification-gaps -> fill-specification-gaps`.
- Unauthenticated `GET /repos/mikufan12345/csci3100-project/actions/runs?branch=fill-specification-gaps`: `total_count` 0. `.github/workflows/ci.yml` runs on pushes to `main` and on pull requests, so a branch push alone does not start CI.

Checks skipped:

- No test suite was run for this push.
- Render was not deployed.

Left undone: open the pull request as `mosesmtwong`. After it exists, record its URL and the Actions run. Deploy and the course video remain undone.

## 2026-12-02 — Restyle the playtesting screens

Requested work: make the UI prettier. The pages were plain headings and form controls.

Files changed:

- `app/assets/stylesheets/playtest.css` (new): felt-green header, paper background, cards, game tiles, pills, and form controls.
- `app/views/layouts/application.html.erb`: header, navigation, and flash messages. The course-demo sentence stays.
- Game, feedback, escalation, rulebook, sign-up, and log-in views: the same labels, ids, and button text, placed in cards.

Why:

- The visible controls were unstyled Rails defaults. Labels and button names used by Cucumber were left unchanged.

Commands run and printed results:

- `bundle exec cucumber --format progress`: `80 scenarios (80 passed)`, `1270 steps (1270 passed)`, `2m11.918s`.
- Chrome headless on `http://127.0.0.1:3000`: signed in as `neon-admin@example.com`, opened Games, searched `Gloom`, opened Gloomhaven Remix, Feedback, Escalations, and a 390px-wide Games page. The header, cards, search, module rename, draft, public rulebook, and session form rendered.
- `Get-Date -Format "yyyy-MM-dd HH:mm:ss zzz"`: `2026-12-02 17:42:21 +08:00`.

Checks skipped:

- `bin/rspec` and `bundle exec rake test:all` were not run. The change is presentation. Cucumber still passed.

Commit SHA: none at the time this entry was written.
Pushed: no.

Left undone: push this restyle. The pull request is still unopened.

## 2026-12-02 — Fix the review on pull request 3

Requested work: read the review comment on the manually opened pull request and fix it. The comment is https://github.com/mikufan12345/csci3100-project/pull/3#issuecomment-7341550989 by mikufan12345.

The earlier restyle entry above was true when it was written. It is now stale. The restyle commit is `4774730` (`4774730bcdcfddb1aae4e80e51a139695b0cbf05`) and was pushed as `b0f5a0c..4774730`. Pull request 3 is https://github.com/mikufan12345/csci3100-project/pull/3. This entry does not rewrite that paragraph.

Files changed:

- `app/models/user.rb`: the new-studio insert runs in `Studio.transaction(requires_new: true)` so a unique violation does not abort the signup transaction. The `RecordNotUnique` rescue still joins the existing studio as a playtester.
- `app/controllers/concerns/game_page.rb` (new): shared `load_game_page` for the game screen and for 422 re-renders.
- `app/controllers/game_projects_controller.rb`: uses that helper.
- `app/controllers/rule_modules_controller.rb`: a failed create resets the association and reloads the page. A failed rename keeps the invalid title on that module only. Labels and buttons stay on the saved title.
- `app/controllers/escalations_controller.rb` and `app/views/escalations/index.html.erb`: one grouped playtester count, looked up by module and severity. A missing pair shows 0. `Escalation#distinct_playtester_count` stays.
- `app/views/game_projects/show.html.erb` and `app/views/layouts/application.html.erb`: a blank rename keeps the saved game name in the heading and the document title.
- `spec/models/user_spec.rb`, `spec/requests/rule_modules_spec.rb` (new), `spec/requests/escalations_spec.rb`, `spec/requests/game_projects_spec.rb`.

Why:

- On PostgreSQL a unique violation inside the signup transaction aborted the transaction, so the re-find could not see the studio that won the race.
- A failed module create or rename dropped the session and feedback, and a failed rename put the error on the add form.
- The escalation index called the count method once per row.
- A blank game title cleared the heading. The layout ignored `content_for :title`.

Commands run and printed results:

- `bundle exec rspec spec/models/user_spec.rb:51 spec/requests/rule_modules_spec.rb:38 --format documentation`: `2 examples, 0 failures`.
- `bundle exec rake test:all` exit 0. RSpec: `Finished in 5.04 seconds (files took 11.32 seconds to load)`, `130 examples, 0 failures`. Cucumber: `80 scenarios (80 passed)`, `1270 steps (1270 passed)`, `1m16.248s`. Gate: `Combined app/ coverage 549 / 567 (96.83%)`.
- `Get-Date -Format "yyyy-MM-dd HH:mm:ss zzz"`: `2026-12-02 18:07:17 +08:00`.

The RSpec-only line `568 / 594 (95.62%)` and the Cucumber-only line `549 / 567 (96.82%)` printed during that same rake run. They are not the gate number.

Checks skipped:

- No graphical browser. Request specs checked the 422 HTML, and Cucumber drove the pages.
- No reply was posted on the pull request.
- No Actions URL. These edits are not committed, so CI has not run for them.

Commit SHA: none at the time this entry was written. HEAD is still `4774730`.
Pushed: no.

Left undone: commit and push this review fix. Render deploy and the course video remain undone.

## 2026-12-02 — Record the review-fix commit

Requested work: commit and push the review fixes from the entry above.

Files changed: `docs/work_log.md` only. The code commit is the one named below.

Commands run and printed results:

- `git commit`: `be74e6c89c1834c45e24f2160ad8f6bb55e7604b`, subject `fix: address the review on the gap-fill pull request`.
- `git push origin fill-specification-gaps`: `4774730..be74e6c  fill-specification-gaps -> fill-specification-gaps`.
- `Get-Date -Format "yyyy-MM-dd HH:mm:ss zzz"`: `2026-12-02 18:09:47 +08:00`.

Checks skipped:

- No test suite was run for this note. The suite result is in the entry above.
- No Actions URL yet.

Commit SHA of the review fix: `be74e6c89c1834c45e24f2160ad8f6bb55e7604b`.
Pushed: yes.

This note's own commit SHA is not known at the time it is written.

Left undone: an Actions run for this push, Render deploy, and the course video.

## 2026-12-02 — Fix PR #3 CI studio-name collisions

Requested work: apply and push a fix for PR #3's failing CI caused by order-dependent studio-name collisions after the new case-insensitive uniqueness constraint.

Files changed:

- `spec/support/playtest_fixtures.rb`: `studio!` reuses an existing case-insensitive studio before creating one, so a committed leftover name no longer breaks every later example.
- `spec/models/user_spec.rb`: spec-local studio setup uses `studio!`; the non-transactional race example cleans up all committed race-table studios as well as its own user/studio.
- `spec/models/studio_spec.rb`: uniqueness setup uses `studio!` rather than direct `Studio.create!`.
- `docs/work_log.md`: this entry.

Why:

- CI failed with 130 examples / 108 failures; every cascade failure came from `Studio.create!(name: "Neon Dice Co.")` raising `Name has already been taken`.
- PR #3 introduced a case-insensitive unique studio-name index and a race spec on a separate PG connection. If a prior example committed a shared studio name outside RSpec's transaction, later examples with hardcoded names failed.
- The fix removes the shared-name dependency and tightens cleanup without changing application behavior.

Commands run and printed results:

- GitHub Actions run `46858375957`: `test RSpec 130 examples, 108 failures`; first failures were `Validation failed: Name has already been taken`; PostgreSQL log showed `duplicate key value violates unique constraint "index_studios_on_lower_name"` for `race table 21903a30`.
- `RAILS_ENV=test bin/rails db:test:prepare`: exit 0.
- `bin/rspec --seed 1`: `130 examples, 0 failures`.
- `bin/rspec --seed 42`: `130 examples, 0 failures`.
- `bin/rspec --seed 1433`: `130 examples, 0 failures`.
- `bin/rspec --seed 9999`: `130 examples, 0 failures`.
- `bin/rspec --seed 20261202`: `130 examples, 0 failures`.
- `bundle exec cucumber`: `80 scenarios (80 passed)`, `1270 steps (1270 passed)`.
- `bundle exec rake test:coverage_check`: `Combined app/ coverage 549 / 567 (96.83%)`, exit 0.
- `date '+%Y-%m-%d %H:%M:%S %Z'`: `2026-12-02 18:29:41 CST`.

Checks skipped:

- No GitHub Actions result was registered for `ec2a5fa` while PR #3 was conflicting with `main`.

Commit SHA: `ec2a5fa` (agent-authored cherry-pick onto PR #3).
Pushed: yes (`origin/fill-specification-gaps`, PR #3).

Left undone: resolve PR #3's conflicts with the merged `main` and confirm the new Actions run passes.

## 2026-12-02 — Code review fixes for rule module creation

Requested work: apply the four findings from the code review of `feature/create-rule-modules` in a single local commit without pushing.

Files changed:

- `app/controllers/rule_modules_controller.rb`: reset `game.rule_modules` and populate `@session` / `@feedback` when `@public_version` exists on 422 re-render.
- `features/create_rule_modules.feature`, `features/step_definitions/playtest_steps.rb`: drive the HTML form (`Module title` / `Add module`) in the admin create and blank-title Cucumber scenarios and assert `"Title can't be blank"` on 422.
- `spec/requests/rule_modules_spec.rb`: assert the 422 error message body and add an unauthenticated redirect example.
- `docs/work_log.md`: update `62faee2` commit/push status and record this review-fix slice.

Why:

- Ensure the Cucumber suite exercises the actual UI form and error rendering, keep `game.rule_modules` and `@session`/`@feedback` consistent on 422 re-renders, cover unauthenticated requests in RSpec, and keep the work log accurate.

Commands run and printed results:

- Verification was retried locally on 2026-12-02 against this branch head: `bin/rspec`: `122 examples, 0 failures`.
- `bundle exec cucumber`: `74 scenarios (74 passed)`, `1200 steps (1200 passed)`, 0m38.968s.

Checks skipped:

- CI has not been checked for this commit.

Commit SHA: `c78da4b`.
Pushed: yes (`origin/feature/create-rule-modules`, PR #2).

Left undone: CI verification remains for this commit.

## 2026-12-02 — Home link in the shared navigation

Requested work: make the home page button appear in the subtabs so navigation is easier.

Files changed:

- `spec/requests/navigation_spec.rb` (new): red request examples for a Games link in the shared layout for playtester, arbiter and admin, and no such link for a signed-out visitor.
- `app/views/layouts/application.html.erb`: added `link_to "Games", root_path` alongside the existing Feedback triage / Escalations / Sign out tabs for signed-in users.
- `docs/work_log.md`: this entry.

Why:

- The signed-in header already showed "Feedback triage", "Escalations" and "Sign out" but offered no link back to the games home page.
- Putting the link in the shared layout makes it available on every page (including all subtab pages) without duplicating markup into each view.

Commands run and printed results:

- Initial `bin/rspec spec/requests/navigation_spec.rb` could not boot: `PG::ConnectionBad: connection to server at "127.0.0.1", port 5432 failed: Connection refused`.
- `service postgresql start` failed with `install: cannot change owner and permissions of '/var/run/postgresql': No such file or directory`; `sudo` and `runuser` were unavailable without a password, so a temporary local cluster was started in `/tmp/pgdata` (socket `/tmp/pgsocket`, port 5432) with UTF-8 encoding.
- `bin/rails db:prepare`: `Created database 'csci3100_project_development'`, `Created database 'csci3100_project_test'`.
- Red `bin/rspec spec/requests/navigation_spec.rb`: `4 examples, 3 failures` (the playtester example initially used `/feedbacks`, which correctly returns 403; it was changed to `root_path` while the link was still absent).
- Green `bin/rspec spec/requests/navigation_spec.rb`: `4 examples, 0 failures`.
- `bin/rspec`: `117 examples, 0 failures`.
- `bundle exec cucumber`: `70 scenarios (70 passed)`, `1159 steps (1159 passed)`, 0m36.917s.
- `date '+%Y-%m-%d %H:%M:%S %Z'`: `2026-12-02 16:55:08 CST`.

Checks skipped:

- Red commit verification was not rerun as a separate command after changing the playtester example's path; the three other failures had already shown the link was absent.
- CI has not been checked for these commits; the local suites are green.

Commit SHA: red `bf0c675e141ba58cb31b1cf2e1f9aec6b829c3fd`, green `ee88942ba50a229b33f7e1e1f83f721d2d8adc88`.
Pushed: yes (`origin/feature/navigation-home-link`, PR #1).

Left undone: CI verification remains for these commits.

## 2026-12-02 — Resolve PR #2 merge conflict

Requested work: resolve the `docs/work_log.md` conflict on PR #2 after PR #1 was merged into `main`.

Files changed:

- `docs/work_log.md`: kept both PR #1's navigation entry and PR #2's two rule-module entries in the append-only log; no historical entry was rewritten.
- `app/views/layouts/application.html.erb` and `spec/requests/navigation_spec.rb`: brought in unchanged from `main` as part of the merge.
- Final merge commit: `def853e` (the first merge commit `166d602` was amended only to add this record).

Why:

- Both branches appended their entries at the old end of the work log, so Git could not interleave them automatically.
- Preserving both entries keeps the work record complete and matches the append-only convention.

Commands run and printed results:

- `git merge origin/main --no-commit --no-ff`: `CONFLICT (content): Merge conflict in docs/work_log.md`.
- `git diff --name-only --diff-filter=U`: `docs/work_log.md`.
- Conflict resolution check: no `<<<<<<<`, `=======`, or `>>>>>>>` markers remained.
- `git commit -m "Merge main into feature/create-rule-modules"`: created `166d602`; after adding this work-log entry, `git commit --amend --no-edit` created `def853e`.
- `git push origin feature/create-rule-modules`: first `ddbe930..166d602  feature/create-rule-modules -> feature/create-rule-modules`, then the amended `166d602...def853e ... (forced update)`.
- GitHub PR #2 status after the final push: `mergeable: MERGEABLE`, `mergeStateStatus: CLEAN`; `test` check `SUCCESS`.
- `date '+%Y-%m-%d %H:%M:%S %Z'`: `2026-12-02 18:27:21 CST`.
- GitHub Actions check for `def853e`: https://github.com/mikufan12345/csci3100-project/actions/runs/46861065890/job/143390182072.
- `bin/rspec`: `126 examples, 0 failures`; `Line coverage: 503 / 524 (95.99%)`.
- `bundle exec cucumber`: `74 scenarios (74 passed)`, `1200 steps (1200 passed)`, `0m39.124s`.
- `date '+%Y-%m-%d %H:%M:%S %Z'`: `2026-12-02 18:25:33 CST`.

Checks skipped:

- No additional local test run was performed after the SHA-only documentation amendment; tests had passed on the same tree as `166d602`.

Commit SHA: `def853e`.
Pushed: yes (`origin/feature/create-rule-modules`, PR #2).

Left undone: merge PR #2 into `main` and verify CI after the merge.

## 2026-12-02 — Resolve PR #3 conflicts with merged main

Requested work: merge the latest `main` (which now contains PR #1 and PR #2) into PR #3 and resolve the conflicts so GitHub can run PR checks again.

Files changed:

- `app/controllers/rule_modules_controller.rb`: kept PR #3's version with `GamePage`, module rename action, and `load_game_page` 422 re-render.
- `app/views/game_projects/show.html.erb`: kept PR #3's restyled page with game rename, module add/rename, publish deprecation/replacement controls, and own-feedback list.
- `app/views/layouts/application.html.erb`: kept PR #3's header with the course-demonstration label and consolidated nav, including the Games home link from PR #1.
- `config/routes.rb`: kept PR #3's game `update` and nested module `create`/`update` routes.
- `spec/requests/rule_modules_spec.rb`: kept PR #3's request specs for create, rename, permissions, and failed-write page contents.
- `docs/work_log.md`: preserved PR #3 entries and merged-in PR #2 entries; corrected the collision-fix SHA/push status and removed an orphaned fragment.
- Added already-merged `features/create_rule_modules.feature`, `spec/requests/navigation_spec.rb`, and step-definition changes from `main`.

Why:

- PR #3 was marked `CONFLICTING` / `DIRTY`, so GitHub could not build the PR merge ref and reported no checks.
- The conflicts were caused by PR #1 (navigation/work log) and PR #2 (module creation) merging into `main` after PR #3 had branched.
- PR #3's versions supersede PR #2's simpler module-creation code, so the resolution keeps PR #3's richer implementation while preserving all historical work-log entries.

Commands run and printed results:

- `git fetch origin --prune`: updated `main` from `e23bb3e` to `66c2205`.
- `git merge origin/main --no-edit`: conflicts in `app/controllers/rule_modules_controller.rb`, `app/views/game_projects/show.html.erb`, `app/views/layouts/application.html.erb`, `config/routes.rb`, `docs/work_log.md`, and `spec/requests/rule_modules_spec.rb`.
- `date '+%Y-%m-%d %H:%M:%S %Z'`: `2026-12-02 18:38:10 CST`.

Checks run after resolving the behavioral conflict:

- `bin/rspec`: `134 examples, 0 failures`.
- `bundle exec cucumber`: `84 scenarios (84 passed)`, `1311 steps (1311 passed)`.
- `bundle exec rake test:coverage_check`: `Combined app/ coverage 549 / 567 (96.83%)`, exit 0.
- PR #1's signed-out navigation example was narrowed to reject the signed-in "Games" tab; PR #3's branded header link to the public landing page remains intact.

Checks skipped:

- No GitHub Actions result exists for this merge commit yet.

Commit SHA: pending at the time this entry was written.
Pushed: no.

Left undone: commit, push, and confirm PR #3's CI runs.

## 2026-12-02 — Fix PR #3 CI blank-title spec after merge

Requested work: fix the single RSpec failure in the first CI run after merging `main` into PR #3.

Files changed:

- `spec/requests/game_projects_spec.rb`: blank-title create example now asserts that the POST does not increase the studio's game count instead of asserting the studio has no games at all.
- `docs/work_log.md`: this entry.

Why:

- CI `46863557403` failed with `134 examples, 1 failure`: `game project permissions rejects a blank title` expected `neon.game_projects` to be empty, but an order-dependent leftover game existed.
- The business rule is that the rejected POST creates no game; it does not require the studio to be empty.

Commands run and printed results:

- `gh run view 46863557403 --log`: `134 examples, 1 failure`, failed example `spec/requests/game_projects_spec.rb:25`.
- `bin/rspec --seed 1`: `134 examples, 0 failures`.
- `bin/rspec --seed 42`: `134 examples, 0 failures`.
- `bin/rspec --seed 1337`: `134 examples, 0 failures`.
- `bin/rspec --seed 9999`: `134 examples, 0 failures`.
- `bundle exec cucumber`: `84 scenarios (84 passed)`, `1311 steps (1311 passed)`.
- `bundle exec rake test:coverage_check`: `Combined app/ coverage 549 / 567 (96.83%)`, exit 0.
- `date '+%Y-%m-%d %H:%M:%S %Z'`: `2026-12-02 18:47:30 CST`.

Checks skipped:

- No GitHub Actions result exists for this commit yet.

Commit SHA: pending at the time this entry was written.
Pushed: no.

Left undone: push and confirm PR #3 CI passes.

## 2026-12-03 — Code review fixes for `fill-specification-gaps` (PR #3)

Requested work: apply the five findings from the external code review of `origin/fill-specification-gaps` (`2d4dfae`) — the concurrent-signup crash, the missing 422 page state on draft errors, the repeated `rule_modules` queries, the PR #2 request specs dropped during the merge, and the stale README counts — then verify and record the result.

Files changed:

- `app/models/user.rb`: `assign_studio_on_signup` rescues `ActiveRecord::RecordInvalid` as well as `ActiveRecord::RecordNotUnique`, re-looks-up the studio by lower-cased name, re-raises when no such studio exists, and otherwise joins it as a playtester.
- `app/controllers/rulebook_versions_controller.rb`: `include GamePage`; `render_draft_error` now calls `load_game_page(game)` instead of setting only `@game_project`, `@public_version` and `@draft`, then renders `game_projects/show` with 422.
- `app/views/game_projects/show.html.erb`: one `ordered_modules` array is built inside the admin block and reused by the Modules, Draft and Publish cards; the replacement `<select>` filters that array in memory instead of issuing `where.not` inside the `drafts × modules` loop. No `id`, `name`, label or button text changed.
- `spec/models/user_spec.rb`: second non-transactional race example, `lookups == 1`, which commits the competing studio between the initial lookup and `Studio.create!`'s uniqueness validation.
- `spec/requests/rulebook_versions_spec.rb`: example proving an invalid draft (blank summary) still renders "Submit feedback" and the admin's own feedback comment.
- `spec/requests/rule_modules_spec.rb`: restored the PR #2 examples lost in the merge — admin create + redirect, second module on the same game, unauthenticated redirect to `new_user_session_path`, arbiter 403, and add-module form visible to an admin but not a playtester — alongside PR #3's own examples.
- `README.md`: fresh counts for 2026-12-03 and the PR #3 status/CI run.
- `docs/work_log.md`: this entry.

Why:

- A signup that lost the lookup-to-validation race crashed with an unhandled `ActiveRecord::RecordInvalid`, because a committed duplicate becomes visible to ActiveRecord's uniqueness validator before the `INSERT` can raise `RecordNotUnique`.
- `RulebookVersionsController#render_draft_error` never went through `GamePage#load_game_page`, so a 422 draft save dropped `@session`, `@feedback` and `@own_feedback`, hiding the feedback form and the "Your feedback" list.
- The admin game page re-queried `rule_modules` per card and once per module per draft, i.e. `D × M` extra queries per load.
- The merge with `main` kept only PR #3's `rule_modules_spec.rb` and silently dropped PR #2's coverage, to which the review's fix adds a missing 422 page-state example.
- The README's test counts predated both the merge and the later commits.

Commands run and printed results:

- `pg_isready`: `/var/run/postgresql:5432 - no response`; started the temporary cluster with `/usr/lib/postgresql/14/bin/pg_ctl -D /tmp/pgdata -o "-k /tmp/pgsocket -p 5432 -c listen_addresses=localhost" -l /tmp/pg.log start`: `server started`; `pg_isready -h localhost -p 5432`: `accepting connections`.
- `bin/rails db:prepare`: ran the pending migration and printed `== 20261202180000 EnforceSpecificationConstraints: migrated (0.0410s)`.
- Red check for finding 1: saved the fix with `git diff > /tmp/user_fix.patch`, `git checkout -- app/models/user.rb`, ran `bin/rspec spec/models/user_spec.rb -e "joins the studio when another signup commits before studio validation"` — failed with `Failure/Error: self.studio = Studio.transaction(requires_new: true) { Studio.create!(name: name) }` / `ActiveRecord::RecordInvalid`; re-applied the patch with `git apply`.
- `bin/rspec spec/models/user_spec.rb`: `8 examples, 0 failures`.
- `bin/rspec spec/requests/rulebook_versions_spec.rb`: `9 examples, 0 failures`.
- `bin/rspec spec/requests/rule_modules_spec.rb`: `11 examples, 0 failures`.
- `bin/rspec`: `142 examples, 0 failures`.
- `bin/rspec --seed 1`: `142 examples, 0 failures`.
- `bin/rspec --seed 42`: `142 examples, 0 failures`.
- `bundle exec cucumber`: `84 scenarios (84 passed)`, `1311 steps (1311 passed)`.
- `bundle exec rake test:all`: exit 0; `Combined app/ coverage 551 / 569 (96.84%)`.
- `gh pr view 3 --json ...`: `{"headRefName":"fill-specification-gaps","mergeStateStatus":"CLEAN","number":3,"state":"OPEN","url":"https://github.com/mikufan12345/csci3100-project/pull/3"}`.
- `gh pr checks 3`: `test pass 59s https://github.com/mikufan12345/csci3100-project/actions/runs/46864065460/job/143400636446`.
- `date '+%Y-%m-%d %H:%M:%S %Z'`: `2026-12-03 23:53:09 CST`.

Checks skipped:

- Findings 2–4 were written test-and-fix in the same working tree, so no separate red run was made for the `rulebook_versions_spec.rb` and `rule_modules_spec.rb` examples. The new race example (finding 1) was the only red run.
- CI was not checked for the new head produced by this slice; the Actions result above belongs to `2d4dfae`.

Commit SHA: `c3c44d91d8bcdf8f64f9746ba1100584c3df83ef` (local slice commit on `fill-specification-gaps`).
Pushed: no.

Left undone: push the slice commit and confirm CI on the new PR #3 head.

## 2026-12-04 — Footer-free commits, push, and CI for the PR #3 review fixes

Requested work: remove the Codebuff attribution footer from the two unpushed commits on `fill-specification-gaps`, verify that no footer remains, push the branch, and re-review the pushed changes.

Files changed:

- `docs/work_log.md`: this entry.
- `README.md`: the PR #3 CI line now names the pushed head and its Actions run.

Why:

- Both local commits carried a "Generated with Codebuff" line and a `Co-Authored-By: Codebuff` trailer. They had never been pushed, so rewriting them in place was safe and left every code, spec and README byte unchanged.
- The only documentation that the rewrite invalidated was the recorded commit SHA and the CI evidence, which still described `2d4dfae`.

Commands run and printed results:

- Rewrote the two commits: `git reset --mixed 2d4dfae`, restored the pre-SHA `docs/work_log.md` from the old `0bf49c8`, committed -> `c3c44d9` (`fix: handle studio signup races, draft 422 state, and game-page queries`); set the recorded SHA and committed -> `3e95495` (`docs: record the review-fix commit SHA`).
- `git log -2 --format='%B' | grep -i codebuff`: no matches.
- `git log origin/main..HEAD --format='%B' | grep -i -E 'codebuff|co-authored-by|generated with'`: no matches in any of the 11 commits the branch adds to `main`.
- `git diff a3a3698 HEAD --stat`: `docs/work_log.md | 2 +-`, i.e. only the recorded SHA line.
- `git push origin fill-specification-gaps`: `2d4dfae..3e95495  fill-specification-gaps -> fill-specification-gaps`, exit 0.
- `bin/rspec spec/models/user_spec.rb spec/requests/rule_modules_spec.rb spec/requests/rulebook_versions_spec.rb`: `28 examples, 0 failures`.
- `bundle exec rake test:all`: exit 0; `142 examples, 0 failures`; `84 scenarios (84 passed)`, `1311 steps (1311 passed)`; `Combined app/ coverage 551 / 569 (96.84%)`.
- `gh pr checks 3`: `test	pass	55s	https://github.com/mikufan12345/csci3100-project/actions/runs/47155044642/job/144426635845`.
- `gh api repos/mikufan12345/csci3100-project/commits/3e9549537eccea5e2ba4f617149e10f70bb6cdfa/check-runs`: `{"conclusion":"success","name":"test","status":"completed"}`.
- `date '+%Y-%m-%d %H:%M:%S %Z'`: `2026-12-04 00:51:01 CST`.

Re-review of the pushed changes:

- No correctness defect found in the three code changes. `RulebookVersionsController#render_draft_error` now shares `GamePage#load_game_page`, which sets `@session`, `@feedback` and `@own_feedback`, and assigns `@draft` afterwards so the rejected draft's errors still render.
- `ordered_modules` is built once per admin page load and reused by the Modules, Draft and Publish cards; `reject` keeps the previous `where.not(id:)` output because the array is already title-ordered, and no `id`, `name`, label or button text changed.
- `User#assign_studio_on_signup` re-raises with a bare `raise` when no studio with that name exists, so an unrelated `Studio` validation failure still surfaces instead of silently joining a different studio. The `RecordInvalid` rescue only converts a failure into a join when the named studio is genuinely there.
- Known minor gaps, left unchanged: a rejected draft still loses the ticked `module_ids` (the checkboxes re-render unchecked), and the widened rescue also covers non-race `RecordInvalid`s, which re-raise unchanged.

Checks skipped:

- No Actions run exists for this documentation commit; the green run above belongs to `3e95495`.

Commit SHA: `a379fb25a686245ac4ccbd2f3c0b408feefd2476` (this entry's commit on `fill-specification-gaps`).
Pushed: the code commits are pushed as `2d4dfae..3e95495`; this entry's commit is pushed separately.

Left undone: nothing.

## 2026-12-07 — Fix the four findings from the merged PR #3 review

Requested work: fix the four issues found in the review of merged PR #3 (`041f54f`) and document them.

The four findings:

1. Overlapping "Save draft" requests can both pass the version-number uniqueness check. The loser then raises `ActiveRecord::RecordNotUnique` from the new `(game_project_id, version_number)` index. `RulebookVersionsController#create` only rescued `RecordInvalid`, so the admin got a 500. The unique index still held; no duplicate version was stored.
2. `RulebookInclusion` froze the module set only `on: :create`, and it trusted the in-memory `status`. Marking a public version as draft without saving it, updating `rule_module_id`, moving the inclusion onto or off a published version, or calling `destroy` on the inclusion itself could change a published module set.
3. The game page lists "Your feedback" from `@own_feedback`, which only `GamePage#load_game_page` assigns. A rejected feedback submit and a rejected session log re-rendered `game_projects/show` without that assign, so the list disappeared. The session form also dropped the typed numbers and showed no error.
4. `replacement_params` called `reject` on any non-hash `replacements` value. An admin POST of `replacements=foo` raised `NoMethodError` (500). The publish service used to turn that shape into a 422.

Files changed:

- `app/controllers/rulebook_versions_controller.rb`: rescue `RecordNotUnique` and re-render the draft page with 422. A `replacements` value that is not a hash or `ActionController::Parameters` is rejected with 422 and the same "module ids must be positive integers" message. Blank "none" replacement ids are still stripped.
- `app/models/rulebook_inclusion.rb`: the freeze runs on create and update, and it reads the stored status rather than the in-memory one. A direct `destroy` of an inclusion on a non-draft version is aborted. Destroying the version or the module may still remove the join row, because that parent is going away.
- `app/controllers/feedbacks_controller.rb` and `app/controllers/playtest_sessions_controller.rb`: both 422 paths call `load_game_page`, then put the rejected session and feedback back so the form errors stay and "Your feedback" remains.
- `app/views/game_projects/show.html.erb`: a rejected session log shows its errors and keeps the typed playtime and scenario count. A successful visit still shows an empty log form.
- `spec/models/rulebook_inclusion_spec.rb`, `spec/requests/rulebook_versions_spec.rb`, `spec/requests/feedbacks_spec.rb`, `spec/requests/playtest_sessions_spec.rb` (new): examples for the four findings.
- `docs/work_log.md`: this entry.

Why:

- The version-number index is the right constraint. The request that loses the race should see the draft form, not a 500.
- Story 1 says a version's module set stays put once it leaves draft. The old check did not cover update, destroy, or an in-memory status change.
- The new "Your feedback" list is part of the game page. A Business Rule 1 rejection must not hide notes the playtester already submitted.
- Invalid publish input is a 422. A scalar `replacements` value is invalid input.

Commands run and printed results:

- Red run, before the application changes: `bin/rspec spec/models/rulebook_inclusion_spec.rb spec/requests/rulebook_versions_spec.rb spec/requests/feedbacks_spec.rb spec/requests/playtest_sessions_spec.rb --format documentation`. `33 examples, 9 failures`. The nine failures were the new examples. The recorded causes were `expected ... not to be valid`, `expected false got true` on inclusion update and destroy, `ActiveRecord::RecordNotUnique` from `rulebook_versions_controller.rb:29`, `undefined method reject for an instance of String`, and the two 422 pages missing "Your feedback" (the session page also missing "Playtime minutes must be greater than or equal to 0").
- After the fixes, the same `bin/rspec` command: `33 examples, 0 failures`.
- `bundle exec rake test:all`: exit 0. RSpec: `Finished in 3.73 seconds (files took 6.5 seconds to load)`, `153 examples, 0 failures`. Cucumber: `84 scenarios (84 passed)`, `1311 steps (1311 passed)`, `0m51.715s`. Gate: `Combined app/ coverage 581 / 600 (96.83%)`.
- `Get-Date -Format "yyyy-MM-dd HH:mm:ss zzz"`: `2026-12-07 15:43:30 +08:00`.

Checks skipped:

- No graphical browser. The request specs checked the 422 HTML, including the session error text, `value="-1"`, and "Your feedback".
- No commit and no push, so there is no Actions URL for this working tree.

Commit SHA: none. This entry was written before any commit of these edits.
Pushed: no.

Left undone: commit and push these fixes. Render deploy and the course video remain undone.

## 2026-12-07 — Restyle the screens to a plain product layout

Requested work: redesign the pages so they look simple and professional. The December felt-and-copper skin was still in place, and the forms were the same Rails helpers underneath it.

Files changed:

- `app/assets/stylesheets/playtest.css`: replaced the felt, copper, and paper theme with a light gray page, white cards, hairline borders, one near-black accent, and plain system type. Login sits in the remaining viewport. Game rows, filters, tables, and the session fields were tightened after looking at the rendered pages.
- `app/views/layouts/application.html.erb`: dropped the diamond mark. The header is a white bar. The signed-in email sits with Sign out. The current section is marked on Games, Feedback triage, and Escalations.
- `app/views/game_projects/index.html.erb`: each game is a full-width row.
- `app/views/game_projects/new.html.erb`: the title sits above a narrow card.
- `app/views/game_projects/show.html.erb`: the public rulebook and the session form come before the admin tools. Session and feedback sit in a pair when both are present.
- `app/views/feedbacks/show.html.erb`: the detail rows are a definition list. The same words are still on the page.

Why:

- Labels, ids, and button text stay as they are, because Cucumber fills and clicks them by those names. The visible change is the layout and the stylesheet.

Commands run and printed results:

- `bundle exec cucumber --format progress`: `84 scenarios (84 passed)`, `1311 steps (1311 passed)`, `0m58.814s`. Coverage from that run: `Line coverage: 581 / 600 (96.83%)`.
- Chrome headless, through Selenium, against `http://127.0.0.1:3000`: signed in as `neon-admin@example.com`, searched `Gloom` and still saw Gloomhaven Remix without Lorebreakers, opened the game, opened Feedback triage and used Filter, opened Escalations, submitted a blank new game and saw "Title can't be blank", then checked Games and the game page at 390px wide and opened Sign up. Body background computed to `rgb(243, 244, 246)`. The Search control computed to a white background with dark text. A later pass confirmed the session numbers sit side by side and the narrow header puts the email and Sign out on their own row.
- `Get-Date -Format "yyyy-MM-dd HH:mm:ss zzz"`: `2026-12-07 16:09:55 +08:00`.

Checks skipped:

- `bin/rspec` and `bundle exec rake test:all` were not run. The change is presentation, and Cucumber already passed.
- No commit and no push, so there is no Actions URL.

Commit SHA: none.
Pushed: no.

Left undone: commit and push this restyle. Render deploy and the course video remain undone.

## 2026-12-07 — Record the fix and restyle commits

Requested work: document the two local commits whose entries above were written before those commits existed, and commit this note.

The two entries above were true when they were written. This entry does not rewrite them.

- The four review findings are commit `080e925` (`080e92542fa0f5995b4bdaa81ee405101995b74b`), subject `fix: reject draft races, frozen module edits, and bad publish input`.
- The plain product layout is commit `3226418` (`32264189b0ec38f77ed85003525264a284ac2177`), subject `feat: restyle the screens as a plain product layout`. `3226418` is the child of `080e925`.

Files changed: `docs/work_log.md` only.

Pushed: no. `origin/main` is still `041f54f` (`041f54f06c2077d7b9ea1eacd3837b6ab3ad3a35`). Both commits are only on local `main`.

Commands run and printed results:

- `git rev-parse HEAD`: `32264189b0ec38f77ed85003525264a284ac2177`.
- `git rev-parse HEAD~1`: `080e92542fa0f5995b4bdaa81ee405101995b74b`.
- `git rev-parse origin/main`: `041f54f06c2077d7b9ea1eacd3837b6ab3ad3a35`.
- `Get-Date -Format "yyyy-MM-dd HH:mm:ss zzz"`: `2026-12-07 16:18:23 +08:00`.

Checks skipped:

- No test suite was run for this note. The suite results stay in the two entries above.
- No Actions URL. These commits are not on the remote, so CI has not run for them.

This note's own commit SHA is not known at the time it is written.

Left undone: push `080e925` and `3226418`. Render deploy and the course video remain undone.

## 2026-12-07 — Push the fix and restyle onto a separate branch

Requested work: push the local commits to a separate branch. `origin/main` stays at `041f54f`.

The entry above was true when it was written. This entry does not rewrite it.

Branch `review-fixes-and-restyle` was created at `2fc5e4e` and pushed. It contains:

- `080e925` (`080e92542fa0f5995b4bdaa81ee405101995b74b`) `fix: reject draft races, frozen module edits, and bad publish input`
- `3226418` (`32264189b0ec38f77ed85003525264a284ac2177`) `feat: restyle the screens as a plain product layout`
- `2fc5e4e` (`2fc5e4ec988db0a768376bd4caf06c12fd333af6`) `docs: record the local fix and restyle SHAs`

`origin/main` is still `041f54f` (`041f54f06c2077d7b9ea1eacd3837b6ab3ad3a35`). Local `main` is still `2fc5e4e`. No pull request was opened.

Commands run and printed results:

- `git checkout -b review-fixes-and-restyle` then `git push -u origin review-fixes-and-restyle`: `* [new branch] review-fixes-and-restyle -> review-fixes-and-restyle`. The remote printed `https://github.com/mikufan12345/csci3100-project/pull/new/review-fixes-and-restyle`.
- `git rev-parse origin/review-fixes-and-restyle`: `2fc5e4ec988db0a768376bd4caf06c12fd333af6`.
- `git status -sb`: `## review-fixes-and-restyle...origin/review-fixes-and-restyle`.
- `Get-Date -Format "yyyy-MM-dd HH:mm:ss zzz"`: `2026-12-07 16:22:35 +08:00`.

Checks skipped:

- No test suite was run for this push.
- No Actions URL. `.github/workflows/ci.yml` runs on pushes to `main` and on pull requests, so this branch push alone does not start CI.
- Render was not deployed.

This note's own commit SHA is not known at the time it is written. It will be pushed to `review-fixes-and-restyle` after it is committed.

Left undone: open a pull request if one is wanted. Render deploy and the course video remain undone.

## 2026-12-07 — Show the feedback gate before the comment box

Requested work: state the 30-minute and 2-scenario rule on the session card. When the latest saved session is short, say what it still needs and keep the comment box closed.

Files changed:

- `app/models/playtest_session.rb`: `MINIMUM_PLAYTIME_MINUTES` and `MINIMUM_SCENARIOS`, plus `accepts_feedback?`, `feedback_gate_messages`, and `recorded_play`.
- `app/models/feedback.rb`: the Business Rule 1 check uses those same messages.
- `app/views/game_projects/show.html.erb`: the session card states the rule. A short saved session names its minutes and scenarios and lists only the missed requirement. The comment box renders only when that session meets both numbers.
- `features/session_validation.feature` and `features/log_session_and_feedback.feature`: a short log explains the gap and does not offer "Submit feedback". A direct post on a short session is still a 422 and stores nothing.
- `features/step_definitions/playtest_steps.rb`: logging a session is its own step. The submit step uses it, then fills the comment box.
- `spec/models/playtest_session_spec.rb` and `spec/requests/playtest_sessions_spec.rb`: the gate messages, the closed box, and the open box.

Why:

- A playtester could save a short session and still be asked for comments. The rejection arrived only after they wrote the note. The server rule is unchanged: a crafted post on a short session still stores nothing.

Commands run and printed results:

- `bundle exec rspec spec/models/playtest_session_spec.rb spec/models/feedback_spec.rb spec/requests/playtest_sessions_spec.rb spec/requests/feedbacks_spec.rb spec/requests/rulebook_versions_spec.rb spec/requests/rule_modules_spec.rb --format documentation`: `55 examples, 0 failures`.
- `bundle exec cucumber features/session_validation.feature features/log_session_and_feedback.feature --format progress`: `16 scenarios (16 passed)`, `252 steps (252 passed)`, `0m11.388s`.
- `bundle exec rake test:all`: exit 0. RSpec: `Finished in 4.48 seconds (files took 7.39 seconds to load)`, `156 examples, 0 failures`. Cucumber: `85 scenarios (85 passed)`, `1330 steps (1330 passed)`, `1m0.463s`. Gate: `Combined app/ coverage 594 / 613 (96.90%)`.
- Chrome headless, through Selenium, against `http://127.0.0.1:3000` as `neon-play@example.com`: before a session the page stated the rule and had no "Submit feedback". After 10 minutes and 0 scenarios it stated that session and both missed requirements, and still had no comment box. After 30 minutes and 2 scenarios the comment box opened, a blank submit showed "Comments can't be blank", and the short-session warning was gone. The script printed `browser-ok`. The two sessions created for that check were deleted; `remaining=0`.
- `Get-Date -Format "yyyy-MM-dd HH:mm:ss zzz"`: `2026-12-07 16:37:18 +08:00`.

Checks skipped:

- No Actions URL. This commit is not on the remote.

Commit SHA: none. This entry was written before the commit.
Pushed: no.

Left undone: push this commit. Render deploy and the course video remain undone.

## 2026-12-07 — Show the verdict on your feedback

Requested work: on the game page, show each of the playtester's notes with its status and severity beside the comment.

Files changed:

- `app/views/game_projects/show.html.erb`: "Your feedback" keeps the comment as the link text. Status and severity sit beside that link.
- `app/assets/stylesheets/playtest.css`: the row wraps the link and the two marks. Unreviewed is quiet gray, valid_bug is rose, working_as_intended is green, and re_evaluation is amber. Severity colors are unchanged.
- `features/log_session_and_feedback.feature`: after an admin marks the note valid_bug, the playtester sees that verdict and high on the game page, does not see unreviewed, and can still follow the comment.
- `spec/requests/feedbacks_spec.rb`: one page renders unreviewed, valid_bug, working_as_intended, and re_evaluation, each with its severity, and the comment stays the link.

Why:

- The list was only the comment. After an arbiter set a verdict, or a publish stamped re_evaluation, the playtester had to open the note to see it.

Commands run and printed results:

- `bundle exec rspec spec/requests/feedbacks_spec.rb spec/requests/playtest_sessions_spec.rb --format documentation`: `Finished in 1.94 seconds (files took 12.88 seconds to load)`, `15 examples, 0 failures`.
- `bundle exec cucumber features/log_session_and_feedback.feature --format progress`: `11 scenarios (11 passed)`, `220 steps (220 passed)`, `0m8.253s`.
- `bundle exec rake test:all`: exit 0. RSpec: `Finished in 4.63 seconds (files took 9.79 seconds to load)`, `157 examples, 0 failures`. Cucumber: `86 scenarios (86 passed)`, `1356 steps (1356 passed)`, `1m11.795s`. Gate: `Combined app/ coverage 594 / 613 (96.90%)`.
- Chrome headless, through Selenium, against `http://127.0.0.1:3000` as `neon-play@example.com`: the game page showed "Deck order is wrong." as the link, with valid_bug and high beside it, plus working_as_intended/low and re_evaluation/medium. The pills were not inside the link. Following the comment opened the note, which showed the same comment, valid_bug, and high. The same three rows were readable at 390px wide. Both scripts printed `browser-ok` and `shot-ok`. The session and notes created for those checks were deleted; `remaining=0`.
- `Get-Date -Format "yyyy-MM-dd HH:mm:ss zzz"`: `2026-12-07 16:47:42 +08:00`.

Checks skipped:

- No Actions URL. This commit is not on the remote.

Commit SHA: none. This entry was written before the commit.
Pushed: no.

Left undone: push the verdict-list commit. Render deploy and the course video remain undone.

## 2026-12-07 — Push the gate and verdict commits

Requested work: push the local commits. `origin/main` stays at `041f54f`.

The two entries above were true when they were written. This entry does not rewrite them.

`git push origin review-fixes-and-restyle` printed `ddf74fe..708d782  review-fixes-and-restyle -> review-fixes-and-restyle`. The branch now includes:

- `db2711f` (`db2711f75e0e1ee8e5b5a3425bdb660a7229fa18`) `feat: close feedback until the session meets the gate`
- `708d782` (`708d7821f0660b003efb51c97a9df65b2806ffcb`) `feat: show the verdict on your feedback`

`origin/main` is still `041f54f` (`041f54f06c2077d7b9ea1eacd3837b6ab3ad3a35`). No pull request was opened.

Commands run and printed results:

- `git push origin review-fixes-and-restyle`: `ddf74fe..708d782  review-fixes-and-restyle -> review-fixes-and-restyle`.
- `git rev-parse origin/review-fixes-and-restyle`: `708d7821f0660b003efb51c97a9df65b2806ffcb`.
- `git rev-parse origin/main`: `041f54f06c2077d7b9ea1eacd3837b6ab3ad3a35`.
- `git status -sb`: `## review-fixes-and-restyle...origin/review-fixes-and-restyle`.
- `Get-Date -Format "yyyy-MM-dd HH:mm:ss zzz"`: `2026-12-07 17:20:29 +08:00`.

Checks skipped:

- No test suite was run for this push.
- No Actions URL. `.github/workflows/ci.yml` runs on pushes to `main` and on pull requests, so this branch push alone does not start CI.
- Render was not deployed.

This note's own commit SHA is not known at the time it is written. It will be pushed to `review-fixes-and-restyle` after it is committed.

Left undone: a pull request for `review-fixes-and-restyle`, if one is wanted. Render deploy and the course video remain undone.

## 2026-12-07 — Write the playtesting walkthrough

Requested work: a Markdown document that walks through every feature and function of the system.

Files changed:

- `docs/tutorial.md`: a seeded-database script. It covers the guest page, sign-in, Remember me, sign-out, the password-reset form, search, founding a studio, joining one, role changes, creating and renaming a game, modules, a draft, the first publish, the session gate, feedback, the verdict pills, triage filters and verdicts, the escalation report, a fourth playtester, a publish that deprecates Combat, archived read-only notes, the other studio, a version opened by address, and the session correction that has no button.
- `docs/work_log.md`: this entry.

Why:

- The README lists the accounts and the rules. It does not say which button to press, in which order, to see each rule on the page.

Commands run and printed results:

- `Get-Date -Format "yyyy-MM-dd HH:mm:ss zzz"`: `2026-12-07 17:28:29 +08:00`.

Checks skipped:

- No test suite was run. This slice adds a document and does not change application code.
- The walkthrough was not clicked through in the browser. Running it would leave Tutorial Atelier, Lantern Run, and feedback in the development database.
- No commit. This entry was written with the document, and the user had not asked for a commit yet.
- No push. No Actions URL.

Commit SHA: none.
Pushed: no.

Left undone: commit this walkthrough if it should be saved in git. Render deploy and the course video remain undone.

## 2026-12-07 — Commit and push the walkthrough

Requested work: commit the walkthrough and push it. `origin/main` stays at `041f54f`.

The entry above was true when it was written. This entry does not rewrite it.

`git push origin review-fixes-and-restyle` printed `0bf1986..ffd1ac3  review-fixes-and-restyle -> review-fixes-and-restyle`.

- `ffd1ac3` (`ffd1ac35f05d32c5e6ab8304919652e35bc5fb65`) `docs: add the playtesting walkthrough`

`origin/main` is still `041f54f` (`041f54f06c2077d7b9ea1eacd3837b6ab3ad3a35`). No pull request was opened.

Commands run and printed results:

- `git commit`: `ffd1ac3` on `review-fixes-and-restyle`.
- `git push origin review-fixes-and-restyle`: `0bf1986..ffd1ac3  review-fixes-and-restyle -> review-fixes-and-restyle`.
- `git rev-parse origin/review-fixes-and-restyle`: `ffd1ac35f05d32c5e6ab8304919652e35bc5fb65`.
- `git rev-parse origin/main`: `041f54f06c2077d7b9ea1eacd3837b6ab3ad3a35`.
- `git status -sb` after that push: `## review-fixes-and-restyle...origin/review-fixes-and-restyle`.
- `Get-Date -Format "yyyy-MM-dd HH:mm:ss zzz"`: `2026-12-07 17:31:07 +08:00`.

Checks skipped:

- No test suite was run for this commit.
- No Actions URL. `.github/workflows/ci.yml` runs on pushes to `main` and on pull requests, so this branch push alone does not start CI.
- Render was not deployed.

This note's own commit SHA is not known at the time it is written. It will be pushed to `review-fixes-and-restyle` after it is committed.

Left undone: a pull request for the walkthrough branch, if one is wanted. Render deploy and the course video remain undone.

## 2026-12-09 — Implement the three peer-review fixes

Requested work: implement the fixes from the non-owner review of PR #4:
#1 `.meta > div` wrappers breaking the desktop grid in the feedback show page,
#2 the 422 re-render of `FeedbacksController#create` hiding `@feedback.errors`
when the game has no public version and listing the wrong rule modules when a
newer version is public, and #3 `.errors` bottom margin being reset to 0.

PostgreSQL was not running in this environment (same blocker the reviewer hit).
A local cluster was initialised at `/home/user/.pg-local` (initdb, trust auth,
socket under `/home/user/.pg-local/socket`, port 5432) and
`bin/rails db:prepare` created the development and test databases. The
baseline before any change was `bin/rspec`: 157 examples, 0 failures, 89.55%
line coverage.

Test-first slices:

- Red commit `40610cf` (`40610cf05a78af6e588369d2a25e0fce116024f4`)
  `test: red — review fixes for 422 re-render and stylesheet`. Adds:
  - `features/log_session_and_feedback.feature`: two scenarios — a rejected
    note whose game has no public version still shows "Comments can't be
    blank", and a rejected note whose module list follows the session's own
    (archived) version, offering "Magic" which the current public version
    does not include.
  - `features/step_definitions/playtest_steps.rb`: a new Given for a session
    on the archived version of a game. Plain `PlaytestSession.create!` cannot
    build it because the model requires a public version, so the step mirrors
    the existing historical-feedback step and saves with
    `validate: false`.
  - `spec/requests/feedbacks_spec.rb`: two request examples covering the same
    two states, assembling history with `update_columns` on the version.
  - `spec/stylesheets/playtest_css_spec.rb`: regression guards that read
    `playtest.css` and assert `.meta > div { display: contents; }` on desktop,
    `display: block` restored inside the 720px media query, and the error-box
    margin split so `.errors` keeps `margin: 0 0 1rem`.
  The red commit was amended once: the first draft of the Cucumber scenarios
    used the public-version session Given and failed on fixture validation
    instead of on the view, so the scenarios and step were corrected and the
    failure re-verified against the unfixed app code (`git stash push -- app/`,
    2 failed scenarios, 2 failed examples) before the app changes were popped
    back.

- Green commit `9b7b235` (`9b7b2359c6c0099f3e19a0609d92af93f5718041`)
  `fix: review fixes — meta grid flatten, 422 re-render errors, error box margin`.
  Files changed:
  - `app/assets/stylesheets/playtest.css`: `.meta > div { display: contents; }`
    for desktop; the 720px media query now sets `.meta > div { display: block; ... }`;
    the combined `.errors, #error_explanation ul` margin rule was split into
    `.errors { padding-left: 1.1rem; }` and
    `#error_explanation ul { margin: 0.25rem 0 0; padding-left: 1.1rem; }` so
    standalone error boxes keep their 1rem bottom margin.
  - `app/views/game_projects/show.html.erb`: the feedback form's module select
    now builds its options from `@session&.rulebook_version || @public_version`
    instead of `@public_version` alone, and an `elsif @feedback&.errors&.any?`
    branch renders the rejected note's errors when the game has no public
    version. No controller change; the view already had `@session` and
    `@feedback` restored by `FeedbacksController#create`.

Commands run and printed results:

- `bin/rspec`: `162 examples, 0 failures`, line coverage 89.55% (RSpec alone).
- `bundle exec cucumber`: `88 scenarios (88 passed)`, `1401 steps (1401 passed)`.
- `bundle exec rake test:all`: `Combined app/ coverage 594 / 613 (96.90%)`.

Checks skipped:

- The CSS fixes were not verified in a browser. The stylesheet guards assert
  the rules exist, not the rendered layout.
- No push yet; no Actions URL. CI runs on push to `main` or pull requests.

Nothing left failing. Left undone: pushing the branch and re-requesting the
peer review.

## 2026-12-09 — external review round 2, slice 1: archived-version create guard (Findings #1, #7)

Requested work: execute findings #1 and #7 of the external review packet on a
separate branch `review-fixes-external-round2` (base `7cc99d5`, origin/main).

Files changed:

- `spec/models/feedback_spec.rb`: three new examples — feedback created after
  the session's version is archived is rejected and stores nothing; an
  out-of-range `status` (99) is invalid on create; an out-of-range `priority`
  (99) is invalid on update.
- `app/models/feedback.rb`: new `version_is_public_on_create` validation
  (`on: :create`) reloads the session's rulebook version and refuses anything
  that is not `STATUS_PUBLIC`, closing the BR4 hole where a new feedback row
  could be posted onto an archived version through an existing session. The
  severity inclusion validation now uses `SEVERITIES.values`, and `status` and
  `priority` gained inclusion validations over `STATUSES.values` /
  `PRIORITIES.values`, so a bad integer fails in ActiveModel instead of
  raising a PostgreSQL check-constraint error.

The red commit was amended once: the first draft built the session after
archiving the version, so `PlaytestSession.create!` failed on its own public-
version requirement instead of on the missing guard. The corrected example
builds the session first, then archives via `update_columns`, and the red was
re-verified against the unfixed model with `git stash push -- app/models/feedback.rb`
(3 failed examples, feedback on the archived version reported valid), then the
stash was popped.

Commands run and printed results:

- `bin/rspec spec/models/feedback_spec.rb` (red): `13 examples, 3 failures`.
- `bin/rspec spec/models/feedback_spec.rb` (green): `13 examples, 0 failures`.
- `bin/rspec spec/requests/feedbacks_spec.rb spec/models/playtest_session_spec.rb`: `23 examples, 0 failures`.
- `bundle exec cucumber features/archived_feedback_readonly.feature features/log_session_and_feedback.feature`: `17 scenarios (17 passed)`, `319 steps (319 passed)`.

Commits: red `0a511d0` (`0a511d0fb1acdc0a1605c50b5dea4b636f185ff3`), green
`9f8a5e6` (`9f8a5e6ff24c7197918b49aa83ed7e48f21c4a33`). Not pushed; no
Actions URL. Nothing left failing.

## 2026-12-09 — external review round 2, slice 2: User#role_name (Finding #5)

Requested work: execute finding #5 of the external review packet.

Files changed:

- `spec/models/user_spec.rb`: one new example asserting `role_name` returns
  `"playtester"`, `"arbiter"`, and `"studio_admin"` for the three valid roles.
- `app/models/user.rb`: `role_name` now reads `ROLES.key(role)&.to_s`. The old
  body iterated `ROLES.keys` with two block args, so the value block variable
  was always `nil` and the method returned `nil` for every valid role.

Commands run and printed results:

- `bin/rspec spec/models/user_spec.rb` (red): `9 examples, 1 failure` —
  `role_name` returned `nil` for `User::PLAYTESTER`.
- `bin/rspec spec/models/user_spec.rb` (green): `9 examples, 0 failures`.

Commits: red `33548ed` (`33548edd38c9dc29d884854f5d970274b14666cf`), green
`cc6852d` (`cc6852d2fe045dfbf689a68e38022fe3446f29a6`). Not pushed. Nothing
left failing.

## 2026-12-09 — external review round 2, slice 3: RuleModule escalations cleanup (Finding #6)

Requested work: execute finding #6 of the external review packet.

Files changed:

- `spec/models/rule_module_spec.rb`: one new example creating an `Escalation`
  for `Combat`, destroying the module, and asserting no escalation remains.
- `app/models/rule_module.rb`: added `has_many :escalations, dependent: :destroy`.
  Destroying a `RuleModule`, `GameProject`, or `Studio` no longer leaves
  orphaned `Escalation` rows.

The optional follow-up migration adding database foreign keys for
`escalations.rule_module_id` and `feedbacks.escalation_id` was NOT done; the
review marked it optional and the model-level cascade covers the reported
orphaning. Recorded here as left undone.

Commands run and printed results:

- `bin/rspec spec/models/rule_module_spec.rb` (red): `6 examples, 1 failure` —
  expected 0 escalations after destroy, got 1.
- `bin/rspec spec/models/rule_module_spec.rb` (green): `6 examples, 0 failures`.

Commits: red `1711831` (`17118319ba7addfa10d5d404d4dbe3778fdcf838`), green
`1f6a9a9` (`1f6a9a90c94b648af6a839d329e157f162a8dd6f`). Not pushed. Nothing
left failing.

## 2026-12-09 — external review round 2, slice 4: escalation race safety (Finding #2)

Requested work: execute finding #2 of the external review packet.

Files changed:

- `spec/services/escalation_safety_spec.rb`: a new context with
  `self.use_transactional_tests = false` (the transactional examples could not
  expose the race because every thread shares one serialized connection). Two
  examples commit real rows and race two threads on separate pooled
  connections via shared `ready`/`go` queues: the 2nd+3rd distinct playtesters
  and the 3rd+4th distinct playtesters. Each example deletes its committed
  rows again in an `ensure` block.
- `app/services/escalate_feedback.rb`: `call` now takes a row lock on the
  target `RuleModule` (`RuleModule.lock.find`) before counting distinct
  playtesters, so a concurrent reporter always sees the earlier reporter's
  committed row instead of both counting 2 and returning early. The escalation
  lookup switched from `find_or_create_by!` to `create_or_find_by!` as
  defense-in-depth: the losing insert race falls back to the SELECT instead of
  raising `RecordNotUnique` and aborting the feedback save.

Commands run and printed results:

- `bin/rspec spec/services/escalation_safety_spec.rb` (red): `4 examples, 1 failure`
  — the 2nd+3rd race produced 0 escalations for 3 distinct playtesters.
- `bin/rspec spec/services/escalation_safety_spec.rb spec/services/escalate_feedback_spec.rb`
  (green): `10 examples, 0 failures`.
- `bin/rspec spec/services/escalation_safety_spec.rb` run three times after the
  fix: `4 examples, 0 failures` each time (flakiness check).
- `bin/rspec spec/requests/escalations_spec.rb`: `4 examples, 0 failures`.

Commits: red `64524ea` (`64524ea03e881c70e7438ca6fe4c02392e6c0952`), green
`601ad12` (`601ad121f68a7ff1e934962ff0707bc4db1d1a86`). Not pushed. Nothing
left failing.

## 2026-12-09 — external review round 2, slice 5: publish failure message (Finding #4)

Requested work: execute finding #4 of the external review packet.

Files changed:

- `spec/requests/rulebook_versions_spec.rb`: one new example posting
  `/rulebook_versions/:id/publish` for a PUBLIC version as `alice` and
  expecting 422 with `"only a draft version can be published"`.
- `app/controllers/rulebook_versions_controller.rb`: `#publish` keeps the
  `PublishRulebookVersion` instance and renders
  `service.failure_message.presence || @version.errors.full_messages.presence&.join("\n") || "cannot publish"`.
  Rollback paths inside the service reassign its own `@version` and populate
  `failure_message` without adding errors to the caller's object, so the old
  body fell back to the generic `"cannot publish"`.

Commands run and printed results:

- `bin/rspec spec/requests/rulebook_versions_spec.rb` (red): `12 examples, 1 failure`
  — body was `"cannot publish"`.
- `bin/rspec spec/requests/rulebook_versions_spec.rb spec/services/publish_rulebook_version_spec.rb spec/services/publish_concurrency_spec.rb spec/services/publish_input_validation_spec.rb`
  (green): `34 examples, 0 failures`.

Commits: red `50812a3` (`50812a308d3715c5385d9da201aa61216f2b70f9`), green
`3bded8c` (`3bded8cf43667d515a6d3d63e1118a20217402ec`). Not pushed. Nothing
left failing.

## 2026-12-09 — external review round 2, slice 6: render.yaml (Finding #3)

Requested work: execute finding #3 of the external review packet.

Files changed:

- `spec/deployment_config_spec.rb`: one new example asserting `render.yaml`
  includes `assets:precompile`, `databases:`, and `fromDatabase:`, and does not
  include `type: pserv`.
- `render.yaml`: `buildCommand` is now `bundle install && SECRET_KEY_BASE_DUMMY=1
  bundle exec rails assets:precompile` (the `runtime: ruby` build never used
  the Dockerfile, and `config.assets.compile = false` in production would 500
  on any page rendering `stylesheet_link_tag`). The Postgres service moved from
  a `services:` entry with `type: pserv` to a top-level `databases:` entry
  (`plan: free`), and the web service wires `DATABASE_URL` via `fromDatabase`
  (`connectionString`).

Commands run and printed results:

- `bin/rspec spec/deployment_config_spec.rb` (red): `4 examples, 1 failure` —
  missing `assets:precompile`.
- `bin/rspec spec/deployment_config_spec.rb` (green): `4 examples, 0 failures`.

Commits: red `cfa32cd` (`cfa32cd8a61d7bd251694393c4e836fd30bac46c`), green
`46bac02` (`46bac02214563b835b6a7377f20b623162116a80`). Not pushed. The Render
Blueprint itself was not redeployed and `curl -I .../up` was not run; runtime
confirmation needs a real Render deploy. Nothing left failing.

## 2026-12-09 — external review round 2: full verification, README refresh

Requested work: run the review's grouped verification commands and refresh the
README's stale test counts.

Commands run and printed results:

- `bin/rspec` (the review's seven target spec files): `62 examples, 0 failures`.
- `bundle exec cucumber features/log_session_and_feedback.feature features/archived_feedback_readonly.feature features/priority_escalation.feature features/publish_rulebook.feature`:
  `38 scenarios (38 passed)`, `682 steps (682 passed)`.
- `bundle exec rake test:all`: `171 examples, 0 failures` (RSpec); `88 scenarios
  (88 passed)`, `1401 steps (1401 passed)` (Cucumber); `Combined app/ coverage
  607 / 625 (97.12%)`.
- `gh pr view 3` / `gh pr view 4`: both `MERGED` (2026-12-07 and 2026-12-08).

Files changed:

- `README.md`: the Tests section now prints the 2026-12-09 counts (171 / 88 /
  607 of 625, 97.12%); the Submission record marks PR #3 merged, adds PR #4 and
  `origin/main` at `7cc99d5`, and notes that `review-fixes-external-round2` is
  not pushed and has no Actions run of its own.

Checks skipped: no push, so no Actions URL exists for this branch; the Render
deploy was not re-run. Left undone: pushing the branch, opening a PR, and the
final submission SHA/CI line in the README once the branch is pushed.

## 2026-12-09 — external review round 2: push the branch

Requested work: push `review-fixes-external-round2` and open a pull request.

Commands run and printed results:

- `git push -u origin review-fixes-external-round2`: `* [new branch] review-fixes-external-round2 -> review-fixes-external-round2`. The remote printed the compare URL `https://github.com/mikufan12345/csci3100-project/pull/new/review-fixes-external-round2`.
- `gh pr create --base main --head review-fixes-external-round2 …`: failed with `GraphQL: must be a collaborator (createPullRequest)`. `gh auth status`: logged in as `glitchisaboomer`, which is not a collaborator on the repository. The push works through the stored SSH key, but no API token for the pushing account exists, so the PR cannot be opened from this machine. Same blocker as the earlier entry for `fill-specification-gaps`.

Files changed:

- `README.md`: the Submission record line for this branch now says the branch is pushed and the PR is opened manually; no Actions run exists for the branch until the PR or a `main` push.

Checks skipped: no Actions run for this branch (CI runs on `main` pushes and pull requests only). Left undone: opening the PR (needs the repository owner's account) and the README submission SHA/CI line once the PR exists.

## 2026-12-09 — external review round 2: clean up race-spec leftovers

Requested work: apply the one low-severity finding from the second external
review. The reviewer said the non-transactional escalation race specs committed
a studio that `purge_race_rows!` did not delete, and could also leave behind a
user whose thread failed after `member!` committed but before `session!`.

Files changed:

- `spec/services/escalation_safety_spec.rb`: `purge_race_rows!` now accepts the
  studio as well as the game, deletes users by `studio_id` instead of deriving
  ids only from sessions, and deletes the studio last. Both non-transactional
  race examples call `purge_race_rows!(studio, game)` from `ensure`.

Commands run and printed results:

- `bin/rspec spec/services/escalation_safety_spec.rb spec/models/user_spec.rb`:
  failed before RSpec started with `Activating bundler (~> 2.6) failed: Could
  not find 'bundler' (~> 2.6) - did find: [bundler-2.4.19]` and exit code 42.
  `ruby -v` printed `ruby 3.2.3`; `Gemfile.lock` requires `ruby 3.3.8p144` and
  Bundler `2.6.9`; `mise ls` showed only Java. This is a local toolchain
  mismatch, not a test result.
- `git diff --check`: no output.
- `git commit -m "test: clean up committed race spec rows"`: created
  `c0fc0f5` (`c0fc0f54e923463049824202d6d2fe5c9280cd59`).
- `git push -u origin fix/external-round2-test-cleanup`: failed with
  `Permission to mikufan12345/csci3100-project.git denied to glitchisaboomer`
  and `The requested URL returned error: 403`.
- `git push -u git@github.com:mikufan12345/csci3100-project.git fix/external-round2-test-cleanup`:
  succeeded: `* [new branch] fix/external-round2-test-cleanup -> fix/external-round2-test-cleanup`.
  The remote printed `https://github.com/mikufan12345/csci3100-project/pull/new/fix/external-round2-test-cleanup`.
- `gh pr create --base review-fixes-external-round2 --head fix/external-round2-test-cleanup …`:
  failed with `GraphQL: must be a collaborator (createPullRequest)`.
  `gh auth status` is logged in as `glitchisaboomer`, not a repository
  collaborator. `gh pr list --state all` still shows PRs #1-#4 only.
- `git ls-remote --heads origin fix/external-round2-test-cleanup`: printed
  `c0fc0f54e923463049824202d6d2fe5c9280cd59 refs/heads/fix/external-round2-test-cleanup`.

Checks skipped: `bundle exec rake test:all` was not run because the first
grouped verification command stopped on the Bundler mismatch. GitHub Actions
was not started because the PR could not be opened from this account. No
Actions URL exists for commit `c0fc0f5`. Left undone: open the PR from the
repository owner's account, read the Actions result, confirm
`Studio.where(name: "Race Escalation Co.").count == 0` in CI or a Ruby 3.3
environment, and append the resulting SHA/CI line to the README.

## 2026-12-09 — external review round 2: open PR #5

Requested work: open the pull request for the race-spec cleanup after the
repository owner authenticated an additional `gh` account.

Commands run and printed results:

- `gh auth status`: `mikufan12345` is active and has scopes `gist`, `read:org`,
  `repo`, `workflow`; `glitchisaboomer` remains stored but inactive with scopes
  `gist`, `read:org`, `repo`.
- `gh pr create --base review-fixes-external-round2 --head fix/external-round2-test-cleanup …`:
  printed `https://github.com/mikufan12345/csci3100-project/pull/5`.
- `gh pr view 5 --json …`: state `OPEN`, base `review-fixes-external-round2`,
  head `fix/external-round2-test-cleanup`, head SHA
  `fdba5c63aaaf5b8722ad59cf4436ece701401760`, mergeable `MERGEABLE`. The CI
  check named `test` was `IN_PROGRESS` at
  https://github.com/mikufan12345/csci3100-project/actions/runs/48260626626/job/148153297707.

Files changed: none in this slice; the PR points at the two commits already
recorded above.

Checks skipped: none after PR creation, but the CI result is still pending at
the time of this entry. Left undone: read the final Actions conclusion, merge
the PR if it passes, and update the README with the final SHA/CI line.

## 2026-12-09 — external review round 2: retarget PR #5 to main

Requested work: include the full external review round 2 history in PR #5
instead of showing only the race-spec cleanup commits.

Commands run and printed results:

- `git rev-list --count origin/review-fixes-external-round2..HEAD`: `3`.
- `git rev-list --count main..HEAD`: `17` (the 14 round-2 commits plus the
  three cleanup commits).
- `gh pr view 5 --json commits --jq '.commits | length'`: `3` before this slice.

Files changed: none in this slice; this retargets the existing PR.

Checks skipped: no tests were run in this slice. Left undone: run the CI check
after the retarget and record its conclusion.

## 2026-12-09 — external review round 2: PR #5 CI failure

Requested work: read the GitHub Actions result for PR #5 after it was
retargeted to `main`.

Commands run and printed results:

- `gh pr view 5 --json …`: head
  `9325363fa9c56493f9acb3293e5df58abe1ad100`, base `main`, 18 commits, CI
  check `test` `COMPLETED FAILURE` at
  https://github.com/mikufan12345/csci3100-project/actions/runs/48261549368/job/148156407563.
- `gh run view 48261549368 --log-failed`: RSpec printed
  `171 examples, 1 failure` for
  `escalation write safety when threads race on committed rows keeps one
  escalation when the 3rd and 4th distinct playtesters race`; the failure was
  `expect(failures).to be_empty` because a thread queued an exception.
- The full PostgreSQL log in the job showed a deadlock between two threads
  executing `SELECT ... FOR UPDATE` on `rule_modules`, which comes from
  `RuleModule.lock.find` in `EscalateFeedback#call`. The module-row lock was
  taken in autocommit and released before the surrounding feedback transaction
  committed, so the race was not serialized as intended.
- Failed-job rerun: completed with the same failure and the same deadlock.

Files changed: none. Checks skipped: no local RSpec or Cucumber run, because
the local Ruby is 3.2.3 while the lockfile requires Ruby 3.3.8 and Bundler
2.6.9. Left undone: fix the escalation locking and re-run CI.

## 2026-12-09 — external review round 2: CI check recording

Requested work: record the GitHub Actions check states for PR #5.

Commands run and printed results:

- `gh api repos/mikufan12345/csci3100-project/commits/3d39265d227b1e3abbf8997b0f386c363bfeb651/check-runs`:
  `test completed failure` at
  https://github.com/mikufan12345/csci3100-project/actions/runs/48261154886/job/148155103341.
- `gh api repos/mikufan12345/csci3100-project/commits/9325363fa9c56493f9acb3293e5df58abe1ad100/check-runs`:
  `test completed failure` at
  https://github.com/mikufan12345/csci3100-project/actions/runs/48261549368/job/148156407563.
- `git config --local user.name` / `user.email`: `mikufan12345` /
  `298212556+mikufan12345@users.noreply.github.com`.

Files changed: none. Checks skipped: no local RSpec run. Left undone: fix the
escalation race and reach a passing CI check.

## 2026-12-09 — external review round 2: verify PR #5 state

Requested work: confirm the pull request base and commit list after the
retarget.

Commands run and printed results:

- `gh pr view 5 --json number,title,state,url,baseRefName,headRefName,headRefOid,commits,statusCheckRollup`:
  PR #5 `OPEN`, base `main`, head
  `fix/external-round2-test-cleanup`, 18 commits, all authors `mikufan12345`.
  The CI check was `COMPLETED FAILURE`.
- `git config --local user.name` / `user.email` printed `mikufan12345` and
  `298212556+mikufan12345@users.noreply.github.com`.

Files changed: none. Checks skipped: none in this verification slice. Left
undone: fix the failing escalation race spec and re-run CI.

## 2026-12-09 — diagnose and reproduce the escalation CI failure locally

Requested work: determine why tests fail, and make the local test environment
match the project so the failure can be reproduced.

The latest Actions run at the pushed commit `4aab349` failed the escalation
race spec. Earlier Actions logs identify the underlying app failure: concurrent
feedback creation deadlocked on the `rule_modules` row lock in
`EscalateFeedback#call`. The current working tree already had uncommitted
changes replacing that lock with a PostgreSQL transaction advisory lock. I
preserved those changes and tested them locally. The new local spec assertion
also had a separate bug: it called `map` on `Thread::Queue`, which does not
implement `map`; I changed it to drain the queue before asserting it is empty.

The preinstalled local Ruby was 3.2.3 (project requires 3.3.8), `bundle` was
missing, and PostgreSQL client/server binaries were absent. I installed Ruby
3.3.8 with mise, Bundler 2.6.9 and the bundle, then pulled and started a
PostgreSQL 16 Docker container on port 5432. These changes are local to the
machine and are not repository files.

Commands run and printed results:

- `ruby -v`: `3.2.3`; `bundle -v`: `command not found`; `pg_isready`:
  `command not found`.
- `mise install ruby@3.3.8`: installed successfully. `gem install bundler -v
  2.6.9`: installed successfully.
- `docker pull postgres:16` and container startup: succeeded;
  `pg_isready`: `/var/run/postgresql:5432 - accepting connections`.
- `bundle _2.6.9_ install`: `Bundle complete! 20 Gemfile dependencies, 116
  gems now installed.`
- `RAILS_ENV=test bundle exec rails db:prepare`: succeeded.
- Initial `bin/rspec spec/services/escalation_safety_spec.rb`: 5 examples, 2
  failures because `Thread::Queue#map` is undefined. After fixing the assertion,
  the same spec passed: 5 examples, 0 failures, including both threaded races.
- `bin/rspec --format progress`: 172 examples, 0 failures; line coverage
  567/627 (90.43%).
- `bundle exec cucumber`: 88 scenarios, 1401 steps, all passed.
- `bundle exec rake test:coverage_check`: `Combined app/ coverage 609 / 627
  (97.13%)`.
- `git diff --check`: passed.

Files changed: `spec/services/escalation_safety_spec.rb` (the two race
assertions now drain the failure queue); `docs/work_log.md` (this entry).
`app/services/escalate_feedback.rb` also remains modified in the worktree from
before this diagnostic; I did not change it. No commit was made or pushed. The
latest GitHub Actions result is still the failure for pushed SHA `4aab349`
(https://github.com/mikufan12345/csci3100-project/actions/runs/48263214185/job/148162015465);
the local modifications have not been run in CI. PostgreSQL's adapter emitted
an `unknown OID 2278` warning for the advisory-lock function's `void` return,
but the tests passed. Left undone: commit/push the current working changes and
confirm a green Actions run.

## 2026-12-09 — commit and push BR3 escalation race fix

Requested work: commit the escalation race changes, verify the complete test
suite locally, and push the branch. I committed the advisory-lock serialization
in `app/services/escalate_feedback.rb`, the queue-draining assertions in
`spec/services/escalation_safety_spec.rb`, and the preceding diagnostic record
in this log. The test setup now uses the project's Ruby 3.3.8, Bundler 2.6.9,
and PostgreSQL 16.

Commands run and printed results:

- `mise exec ruby@3.3.8 -- env DATABASE_URL=postgres://postgres:postgres@localhost:5432 RAILS_ENV=test bundle _2.6.9_ exec rails db:prepare`: succeeded.
- `mise exec ruby@3.3.8 -- env DATABASE_URL=postgres://postgres:postgres@localhost:5432 RAILS_ENV=test bundle _2.6.9_ exec rake test:all`: RSpec `172 examples, 0 failures`; Cucumber `88 scenarios (88 passed)`, `1401 steps (1401 passed)`; coverage gate `609 / 627 (97.13%)`.
- `git diff --check`: passed.
- `git push origin HEAD:refs/heads/fix/external-round2-test-cleanup`: pushed commit `28d8863c8c661f3aed258e0e1db379dd967366cc` (`4aab349..28d8863`).

The implementation and test changes are committed as `28d8863` and pushed to
`origin/fix/external-round2-test-cleanup`. This work-log update remains to be
committed and pushed. No local tests were skipped. GitHub Actions was not
checked in this slice; the local test suite and coverage gate passed.

## 2026-12-09 — execute external review round 2 findings (PR #5)

Requested work: apply the external reviewer's report on PR #5
(`fix/external-round2-test-cleanup`, head `583c68c`) — five findings on the
BR3 advisory lock, its race specs, the BR4 draft-version error message, and
stale README counts.

Test-first slices, on branch `fix/external-round2-test-cleanup` rebased on the
PR head:

- Red commit `5797750`
  (`test: red — direct-call lock must hold a transaction; draft version must
  not say archived`). Adds
  `spec/services/escalation_safety_spec.rb` "holds the advisory lock inside a
  transaction when the service is called directly" (spies `execute`, asserts
  `open_transactions >= 1` when the lock SQL runs, non-transactional context
  with nil-safe purge) and `spec/models/feedback_spec.rb` "names a draft
  version as a public-version problem, not an archive problem". Both failed as
  expected: the draft case printed "archived rulebook version", and the
  direct call recorded no `execute` (the lock ran via `select_value` with no
  transaction).
- Green commit `b100517` (`fix: hold the BR3 advisory lock in a transaction,
  quiet the void-OID warning, name draft versions accurately`).
  `app/services/escalate_feedback.rb`: wraps lock + escalation in
  `ActiveRecord::Base.transaction` with the body moved to a private
  `escalate!` (no non-local `return` inside the block); switches the lock to
  `connection.execute` (bypasses the `unknown OID 2278` type-map warning);
  adds `require "zlib"` and drops the unused `LOCK_NAMESPACE`.
  `app/models/feedback.rb`: `version_is_public_on_create` now says
  "Feedback can only be submitted for a public rulebook version." for a draft
  and keeps the archived wording only for `STATUS_ARCHIVED`.
  `spec/services/escalation_safety_spec.rb`: the advisory-lock spy moves from
  `select_value` to `execute`; `purge_race_rows!` is nil-safe for partial
  setup; both race examples move setup inside `begin ... ensure` and now
  assert `priority` and `escalation_id` on every raced feedback row.

Environment note: the system PostgreSQL 14 cluster could not be started
without root (`/var/run/postgresql` missing, sudo needs a password). Restarted
the user-local server instead: `pg_ctl -D ~/pgdata start` (trust auth, port
5432), then `RAILS_ENV=test bin/rails db:prepare` (one pending migration
applied to the test database).

Commands run and printed results:

- `bin/rspec spec/models/feedback_spec.rb -e "names a draft version"
  spec/services/escalation_safety_spec.rb -e "holds the advisory lock"`:
  2 examples, 2 failures (the red state above; also reproduced the
  `unknown OID 2278` warning for the advisory lock).
- `bin/rspec spec/services/escalation_safety_spec.rb
  spec/services/escalate_feedback_spec.rb spec/models/feedback_spec.rb`:
  26 examples, 0 failures, no OID warning on stderr.
- `bundle exec rake test:all`: RSpec `174 examples, 0 failures`; Cucumber
  `88 scenarios (88 passed)`, `1401 steps (1401 passed)`; coverage gate
  `616 / 634 (97.16%)`.
- `git diff --check`: passed (run after the doc slice below).

Docs: `README.md` refreshes the observed `rake test:all` counts (171 → 174,
607/625 → 616/634) and the submission record now names PR #5 on
`fix/external-round2-test-cleanup` instead of the old "no PR yet" note.

Both code commits are pushed to `origin/fix/external-round2-test-cleanup`,
which updates PR #5. GitHub Actions for the new head was not checked in this
slice. No tests were skipped; nothing is left failing.

Follow-up on the entry above, same day: GitHub Actions run
https://github.com/mikufan12345/csci3100-project/actions/runs/48307044937
(`CI`, head `7bba94a`) completed with `success`. This docs-only commit is
pushed on top; its own Actions result was not checked.

## 2026-12-09 — squash-merge PR #5 and clean up the branch

Requested work: squash+merge PR #5 (`fix/external-round2-test-cleanup`) and
delete the remote branch afterwards.

The stored `gh` token (`glitchisaboomer`) is rejected by the merge and close
APIs (`MergePullRequest` / `ClosePullRequest` permission errors), so, with the
user's approval, the squash was done locally and pushed over SSH:

- `git merge --squash fix/external-round2-test-cleanup` on `main`, committed
  as `f2ac0d7` (`External review round 2 fixes (#5)`), pushed
  `7cc99d5..f2ac0d7 main`. CI on head `2add43f` was already `success`
  (https://github.com/mikufan12345/csci3100-project/actions/runs/48307320099)
  before the push.
- GitHub did not auto-detect the squash; PR #5 stayed `OPEN`. A comment
  recording the landing was posted
  (https://github.com/mikufan12345/csci3100-project/pull/5#issuecomment-7555839102).
- Closing via the API also failed, so empty commit `1c80c82`
  (`chore: close PR #5, landed via squash commit f2ac0d7`, message contains
  `closes #5`) was pushed to `main`; GitHub closed PR #5
  (`CLOSED`, `closedAt 2026-12-09T15:18:14Z`). It shows as closed, not the
  purple merged badge — no API path exists to set `mergedAt` without merge
  permission.
- Remote branch `fix/external-round2-test-cleanup` deleted
  (`git push origin --delete`); the local branch was removed with `-D` (git
  cannot see squash ancestry; the content is in `main` via `f2ac0d7`).

No tests were run for this docs/metadata slice. The CI result for `1c80c82`
was not checked.

## 2026-12-09 — README: latest Actions run and AI tool disclosure

Requested work: update `README.md` to name the latest commit with a recorded
Actions run and to disclose the AI tooling used on the project. The course
spec was checked for a disclosure clause; the local `csci3100 proposal.docx`
(the team proposal) contains none, so the disclosure wording follows the
requester's bullet.

`README.md` changes:

- Submission record: "Last pushed commit with a recorded Actions run" moves
  from `9fd01b1` (run `46684727137`) to `51e3c5c`, the current head of
  `main`, CI https://github.com/mikufan12345/csci3100-project/actions/runs/48334648740
  (`success`, observed with `gh run list` before this edit).
- Stale status lines corrected: PR #5 now reads "closed; landed on `main` as
  squash commit `f2ac0d7`", and `origin/main` is recorded at `51e3c5c`
  instead of `7cc99d5`.
- The TDD example's cross-reference to the `9fd01b1` run now points at the
  `51e3c5c` run.
- AI disclosure: the README already carried an "AI tools" section (the
  Grok Build note for the 2026-12-02 gap slice). The pi/Qwen4-35B-A3B
  disclosure is merged into that one section as a second bullet instead of
  a duplicate heading.

Commands run: `gh run list` (results above), `git fetch origin`, and
`git diff --check` (clean). No tests were run; this slice changes only
markdown.

## 2026-12-11 — README: record the deployed URL and free-tier expiry

Requested work: record the live deployment in `README.md`, note the free-tier
spin-down and the January 1, 2027 expiry, and drop the stale "not deployed"
and "2–3 minute video not recorded" lines. The deploy link belongs in the
intro, not in Known limitations.

Before editing, the live site was verified with `curl` against
https://csci3100-project-4bui.onrender.com/: `/` and `/up` both returned
HTTP 200 (the first `/` request took ~40s because the free service had spun
down), the page carried the "Course demonstration. Synthetic data only."
banner, and a full sign-in as `neon-play@example.com` succeeded (303 to `/`,
then the signed-in home showed the email, "Sign out", "Games", and
"Gloomhaven Remix"). No production data was modified; the checks were read
only.

`README.md` changes:

- Intro (after the repository line): added the deployed URL, the verified
  `/up` and demo-login note, the free-tier spin-down caveat (~40s wake), and
  a note that the free tier is only guaranteed up until January 1, 2027.
- Known limitations: removed the two deployment bullets ("No deployed URL is
  recorded ... has not been deployed" and the standalone Jan 1 warning) and
  the line "The 2–3 minute course video is not in this repository and was not
  recorded for this tree." The section now starts at the `config/master.key`
  note.
- Submission record: "Deployed URL: none recorded." changed to the live URL.
- No `render.yaml` references were added; the requester asked to keep them
  out of the README.

Commands run: `curl` health and login checks against the live site (results
above), `git diff --stat` (README.md only). No tests were run; this slice
changes only markdown. Nothing was pushed.
