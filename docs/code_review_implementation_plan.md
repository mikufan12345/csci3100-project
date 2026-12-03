# Code Review Implementation Plan — Issues #1–#13

Date: 2026-12-01

## Scope and baseline

This plan covers the 13 findings from the whole-project code review of the clean checkout at `main` (`2ab5d80`). The review itself was report-only. This document records the proposed implementation work only; it does not change application code.

The review baseline was:

- working tree clean
- `main` at `2ab5d80`
- `bin/rspec`: 59 examples, 0 failures
- `bundle exec cucumber`: 69 scenarios, 69 passed, 1146 steps
- `bundle exec rake test:all`: passed and printed `Combined line coverage of app/: 383 / 407 (94.10%)`

Severity legend: 🔴 Critical · 🟠 High · 🟡 Medium · 🔵 Low

| # | Sev | Finding |
| :-: | :-: | :--- |
| 1 | 🟠 | Concurrent publishes can stamp feedback and then fail in a way that needs explicit serialization/re-checking |
| 2 | 🟠 | Invalid `deprecate_ids` are silently coerced/ignored |
| 3 | 🟠 | Escalation callback needs revalidation and race hardening |
| 4 | 🟡 | Feedback filter option labels render literal `%= name %>` |
| 5 | 🟡 | Drafts with no modules are accepted |
| 6 | 🟡 | `game_project_id` filters accept foreign ids |
| 7 | 🟡 | Missing model/DB integrity for replacement and feedback-module inclusion |
| 8 | 🟡 | `rake test:all` only warns below 80% coverage |
| 9 | 🟡 | README is still the Rails placeholder |
| 10 | 🟡 | CI does not enforce the coverage gate |
| 11 | 🔵 | Puma/Render worker setting mismatch is unverified |
| 12 | 🔵 | Failed draft saves show no validation error |
| 13 | 🔵 | SimpleCov bootstrap is noisy and can mislead standalone runs |

## Project rules that apply to every slice

Do not skip these just because a fix looks small.

1. **Test first.** Add a failing RSpec example and, where the behavior is user-visible, a failing Cucumber scenario.
2. **Commit red tests first.** Commit message should name the issue and story/rule affected.
3. **Implement the smallest green change.** Do not edit assertions to match weaker behavior.
4. **Run targeted checks, then full checks.**
   - targeted RSpec file
   - targeted Cucumber feature
   - full `bin/rspec`
   - full `bundle exec cucumber`
   - `bundle exec rake test:all`
5. **Append to `docs/work_log.md` before finishing the slice.** Record exact commands and printed results. Say explicitly if a check was skipped.
6. **No push unless requested.**
7. **Do not invent a SHA, Actions URL, deployed URL, or coverage number.**

## Important pre-flight revalidation

Two findings need a test-first recheck before production code is changed.

### #1 — Publish concurrency

The current service does call `game.rulebook_versions.lock.load` before doing BR2 work, so many concurrent publishes may already serialize on the existing version rows. The confirmed design weakness is that `@version.status` is checked before the transaction and the stale in-memory object is used later. A second publish of the same draft can therefore pass the draft guard even after another request published it.

The fix should be framed as **explicit serialization + stale-object re-read**, not as “there is definitely no locking today.”

### #3 — Escalation transaction safety

`after_create` runs inside the feedback save transaction, so the “orphan escalation after rollback” concern is likely a false positive. Do **not** blindly move the callback to `after_commit`; that can make atomicity worse.

The likely real issue is the race around `Escalation.find_or_create_by!` on the unique `(rule_module_id, severity)` index. Start with rollback and concurrency specs. If rollback already passes, keep `after_create` and harden the race only.

## Recommended delivery order

| Batch | Issues | Why this order |
| :--- | :--- | :--- |
| A | #4, #6, #12 | Small user-visible fixes with low regression risk |
| B | #13, #8, #10 | Clean up coverage data before enforcing a coverage gate |
| C | #2, #5, #3 | Service/controller behavior and callback hardening |
| D | #7 | Data-integrity constraints after models and services are stable |
| E | #1 | Highest-risk service change; benefits from prior validation work |
| F | #11, #9 | Deployment/docs need verification data and final SHA/URL |

Estimated total active work: **4–7 development days**, with #9 blocked on final deployment information.

---

# Detailed implementation plan

## #4 — Fix literal `%= name %>` option labels

**Severity:** 🟡 Medium  
**Difficulty:** Trivial, 10–20 min  
**Blame:** `f216883`

### Current behavior

In `app/views/feedbacks/index.html.erb`, the filter dropdowns contain:

```erb
><%# broken output %>
>%= name %></option>
>%= game.title %></option>
```

ERB treats these as literal text. The browser shows `%= name %>` instead of `unreviewed`, `low`, `normal`, or a game title.

### Red tests

Add a Cucumber scenario or request-spec body assertion to `spec/requests/feedbacks_spec.rb` or `features/triage_feedback.feature`:

- sign in as an arbiter or admin
- open `GET /feedbacks`
- assert the page contains visible option text:
  - `unreviewed`
  - `valid_bug`
  - `working_as_intended`
  - `re_evaluation`
  - `low`
  - `medium`
  - `high`
  - `normal`
  - `escalated`
  - the studio game titles from the fixture

The important assertion is on rendered text, not just on filter behavior.

### Implementation

In `app/views/feedbacks/index.html.erb`, replace the four malformed fragments:

```erb
<%= "selected" if (params[:status].presence || "unreviewed") == name %>>%= name %></option>
```

with:

```erb
<%= "selected" if (params[:status].presence || "unreviewed") == name %>><%= name %></option>
```

Do the same for severity, priority, and game title.

### Edge cases

- `status=all` still appears as `all statuses`.
- An empty filter still shows `any severity`, `any priority`, and `all games`.
- Existing selected states must still work.

### Acceptance

- Filter labels render human-readable words.
- Existing query filtering behavior is unchanged.

---

## #6 — Return 404 for foreign `game_project_id` filters

**Severity:** 🟡 Medium  
**Difficulty:** Easy, 45–90 min  
**Blame:** `e329d43` for escalations, `f216883` for feedbacks

### Current behavior

Both controllers add a raw filter after a studio-scoped relation:

```ruby
@feedbacks = @feedbacks.where(rulebook_versions: { game_project_id: params[:game_project_id] })
@escalations = @escalations.where(game_projects: { id: params[:game_project_id] })
```

A foreign id cannot leak rows because the base relation is studio-scoped, but the response is a normal empty page instead of the project-required 404 for a foreign record id.

### Red tests

Add request specs:

- `GET /feedbacks?game_project_id=<foreign-game-id>` → 404
- `GET /feedbacks?game_project_id=<missing-id>` → 404
- `GET /escalations?game_project_id=<foreign-game-id>` → 404
- `GET /escalations?game_project_id=<missing-id>` → 404
- `GET /feedbacks?game_project_id=<own-game-id>` → 200 and only matching rows
- `GET /escalations?game_project_id=<own-game-id>` → 200 and only matching rows

Use the existing `find_in_studio` behavior as the source of truth for 404.

### Implementation

In `app/controllers/feedbacks_controller.rb`:

```ruby
if params[:game_project_id].present?
  game = find_in_studio(GameProject, params[:game_project_id])
  return if game.nil?

  @feedbacks = @feedbacks.where(rulebook_versions: { game_project_id: game.id })
end
```

In `app/controllers/escalations_controller.rb`:

```ruby
if params[:game_project_id].present?
  game = find_in_studio(GameProject, params[:game_project_id])
  return if game.nil?

  @escalations = @escalations.where(rule_modules: { game_project_id: game.id })
end
```

Using `rule_modules: { game_project_id: game.id }` is direct because the escalation relation already joins `rule_module`.

### Edge cases

- No filter parameter: unchanged behavior.
- Blank parameter: unchanged behavior.
- Non-numeric id: `find_in_studio` should 404.
- Foreign id on a role-forbidden action still returns 403 first if the role check precedes the filter.

### Acceptance

- A direct URL with another studio's game id returns 404.
- No cross-studio rows can appear.
- In-studio filters still work.

---

## #12 — Show validation errors on failed draft save

**Severity:** 🔵 Low  
**Difficulty:** Easy, 30–60 min  
**Blame:** `6e0bfc1`

### Current behavior

`RulebookVersionsController#create` re-renders `game_projects/show` at 422 on `ActiveRecord::RecordInvalid`, but the view has no error block for the invalid draft.

### Red tests

Add:

- request spec: POST a blank summary draft → 422 and body contains the summary error
- Cucumber scenario: admin submits a blank summary, sees the error, and no draft is created

If #5 is implemented first, add a second scenario for submitting no modules.

### Implementation

Controller:

```ruby
rescue ActiveRecord::RecordInvalid => e
  @draft = e.record
  @game_project = game
  @public_version = game.rulebook_versions.find_by(status: RulebookVersion::STATUS_PUBLIC)
  render "game_projects/show", status: :unprocessable_entity
end
```

View, inside the draft form in `app/views/game_projects/show.html.erb`:

```erb
<% if @draft && @draft.errors.any? %>
  <ul>
    <% @draft.errors.full_messages.each do |message| %>
      <li><%= message %></li>
    <% end %>
  </ul>
<% end %>
```

Prefer `@draft` over reusing `@version` so the already-scoped public version and session forms are unaffected.

### Edge cases

- A valid draft save still redirects to the game page.
- A failed save does not create inclusions.
- The public version is not archived.

### Acceptance

- Failed form submissions explain why.
- Existing successful draft creation remains unchanged.

---

## #13 — Clean up SimpleCov bootstrap

**Severity:** 🔵 Low  
**Difficulty:** Easy, 45–90 min  
**Blame:** `5ec6e18`

### Current behavior

- `SimpleCov.add_filter` is deprecated and emits warnings.
- A standalone `bin/rspec` run after a Cucumber run excludes stale Cucumber results because of `merge_timeout`, then can print misleading coverage.
- Cucumber dry runs start coverage even though they do not exercise app code.

### Red checks

There is no user-facing behavior to test first. Record these checks before and after:

- `bin/rspec --format progress` output must contain no `SimpleCov.add_filter` deprecation warnings.
- `bundle exec cucumber -p dryrun` must not overwrite a useful `coverage/.resultset.json`.
- After `bundle exec rake test:all`, both suite result keys must be present in `coverage/.resultset.json`.

Do not hardcode suite keys until checking the actual file. The current code and work log may use slightly different project names (`Cucumber` vs `Cucumber Features`).

### Implementation

Create one shared setup file, for example `lib/simplecov_setup.rb` or `spec/support/simplecov_setup.rb`, that:

- requires `simplecov`
- sets a project-appropriate `merge_timeout`
- uses `SimpleCov.skip` instead of `SimpleCov.add_filter`
- skips coverage entirely for Cucumber dry-run invocations

Then require it from:

- `spec/rails_helper.rb` before Rails loads
- `features/environment.rb` before cucumber-rails loads Rails
- `test/test_helper.rb` if the Minitest helper is still kept in sync

Suggested filter list:

```ruby
SimpleCov.start do
  project_name project_name
  SimpleCov.skip "/config/"
  SimpleCov.skip "/test/"
  SimpleCov.skip "/spec/"
  SimpleCov.skip "/lib/"
  SimpleCov.skip "/features/"
  SimpleCov.skip "/vendor/"
end
```

For Cucumber dry-run detection, use a reliable parsed option or an explicit environment variable rather than depending on fragile string matching. For example, callers can use `COVERAGE=0 bundle exec cucumber -p dryrun`.

### Acceptance

- No deprecation warnings.
- `rake test:all` still reports combined coverage.
- Standalone runs do not overwrite or misreport combined results.

---

## #8 — Make `rake test:all` fail below 80% coverage

**Severity:** 🟡 Medium  
**Difficulty:** Easy, 30–60 min  
**Blame:** `5ec6e18`

### Current behavior

`lib/tasks/test_all.rake` computes combined coverage and prints:

```ruby
warn "WARNING: below the 80% project target" if percent < 80
```

The task still exits 0.

### Red tests

Extract the parser/gate into a plain Ruby class outside `app/` so it does not affect app coverage. Suggested location: `lib/coverage_gate.rb`.

Add RSpec examples for:

- 79.99% → gate fails
- 80.00% → gate passes
- missing expected suite result → gate fails or reports incomplete
- no relevant app lines → fail closed rather than reporting 100%

Use a temporary JSON fixture in `tmp/` or a string-backed tempfile. Do not depend on the current `coverage/.resultset.json`.

### Implementation

Suggested API:

```ruby
class CoverageGate
  THRESHOLD = 80.0

  def initialize(resultset_path:, required_suites:)
    ...
  end

  def call
    # returns a small result object or raises CoverageGate::Failure
  end
end
```

The rake task should:

1. run RSpec
2. run Cucumber
3. abort if either suite failed
4. parse the result set with `CoverageGate`
5. print the combined percentage
6. abort nonzero if coverage is below 80%

Replace the warning with:

```ruby
abort(format("Combined app/ coverage %.2f%% is below the 80%% target", result.percent))
```

### Acceptance

- Current coverage of 94.10% still passes.
- Synthetic below-threshold coverage fails.
- Missing suite data fails or clearly reports incomplete coverage.

---

## #10 — Enforce coverage gate in CI

**Severity:** 🟡 Medium  
**Difficulty:** Easy, 15–45 min  
**Blame:** initial scaffold plus `803628e`

### Current behavior

`.github/workflows/ci.yml` runs RSpec and Cucumber as separate steps. It does not run the coverage gate.

### Red check

Change the workflow to call the new gate and verify that Actions fails when coverage is synthetically forced below the threshold. To avoid polluting `main`, do this in a temporary branch or test workflow first.

### Implementation options

**Recommended: keep explicit suite steps and add a gate step.**

```yaml
- name: RSpec
  run: bin/rspec --format progress

- name: Cucumber
  run: bundle exec cucumber

- name: Coverage gate
  run: bundle exec rake test:coverage_check
```

Add a rake task that runs only the parser/gate from #8.

**Alternative: replace both steps with `bundle exec rake test:all`.**

This is simpler but hides the individual suite results in one step.

### Acceptance

- CI fails on RSpec failure.
- CI fails on Cucumber failure.
- CI fails on coverage below 80%.
- `continue-on-error` is not present on Cucumber or coverage.

---

## #2 — Validate `deprecate_ids`

**Severity:** 🟠 High  
**Difficulty:** Easy, 45–90 min  
**Blame:** `8648b30`

### Current behavior

`PublishRulebookVersion#initialize` does:

```ruby
@deprecate_module_ids = Array(deprecate_module_ids).map(&:to_i)
```

`"abc"` becomes `0`, nonexistent ids are passed into a scoped `where`, and foreign ids are silently ignored. The publish can succeed without doing the requested deprecation or BR2 stamp.

### Red tests

In `spec/services/publish_rulebook_version_spec.rb`, add examples where publish returns false for:

- `"abc"`
- `nil`
- `0`
- `-1`
- nonexistent positive id
- module id from another game
- mixed valid and invalid ids

For each rejected case assert:

- `@version.errors` contains the validation message
- no module is deprecated
- no `replaced_by_id` is written
- no feedback is stamped to `re_evaluation`
- previous public version remains public
- draft remains draft

Also add one valid case with multiple ids to ensure deduplication does not drop valid deprecations.

### Implementation

Use strict parsing instead of `to_i`:

```ruby
def parse_id(value)
  Integer(value.to_s, 10, exception: false)
rescue ArgumentError, TypeError
  nil
end
```

Normalize before validation:

```ruby
raw_ids = Array(deprecate_module_ids).map { |id| parse_id(id) }
if raw_ids.any?(&:nil?)
  @version.errors.add(:base, "a deprecation id must be an integer")
  return false
end
@deprecate_module_ids = raw_ids.reject { |id| id <= 0 }.uniq
```

Add a validator mirroring `valid_replacements?`:

```ruby
def valid_deprecations?
  @deprecate_module_ids.all? { |id| game.rule_modules.exists?(id: id) }
end
```

Also harden replacement parsing in the same slice. Current `valid_replacements?` uses `to_i` on keys and values; make both strict integers and reject `<= 0`.

### Edge cases

- Duplicate ids should collapse to one module.
- Empty `deprecate_ids` remains valid.
- A valid replacement without a deprecation still triggers BR2 for the old module.
- A module can be both deprecated and replaced.

### Acceptance

- Invalid input returns false and a useful error.
- Valid deprecations behave exactly as before.

---

## #5 — Reject drafts with no modules

**Severity:** 🟡 Medium  
**Difficulty:** Medium, 1–2h  
**Blame:** `6e0bfc1`

### Current behavior

`RulebookVersionsController#create` saves the version, then creates inclusions from whatever `module_ids` were posted. An empty array creates a draft with zero modules.

### Red tests

Request specs:

- POST draft with no `module_ids` → 422, no version created
- POST draft with only blank `module_ids` → 422, no version created
- POST draft with a foreign module id → 422, no version/inclusion created
- POST draft with duplicate ids → one inclusion, valid
- POST draft with valid ids → version and inclusions created

Cucumber:

- admin submits draft with summary but no selected modules
- response is 422
- page shows an error
- no draft appears in the draft list

### Implementation

Validate before saving:

```ruby
module_ids = Array(params[:module_ids]).reject { |id| id.to_s.blank? }.map { |id| parse_id(id) }
```

Reject invalid/non-numeric ids. Then:

```ruby
modules = game.rule_modules.where(id: module_ids).to_a
if module_ids.empty? || modules.size != module_ids.uniq.size
  version.errors.add(:base, "select at least one module belonging to this game")
  @draft = version
  @game_project = game
  @public_version = game.rulebook_versions.find_by(status: RulebookVersion::STATUS_PUBLIC)
  return render("game_projects/show", status: :unprocessable_entity)
end
```

Then save and create inclusions.

### Notes

A model-level validation on `RulebookVersion` is awkward because inclusions are created after the version is persisted. Controller or service-level validation is the smaller, safer fix here. If a future form object is introduced, move this logic there.

### Acceptance

- No draft with zero modules can be created through the UI or direct POST.
- Foreign module ids cannot create inclusions.
- Valid drafts still work.

---

## #3 — Revalidate and harden escalation writes

**Severity:** 🟠 High  
**Difficulty:** Medium, 2–4h  
**Blame:** `e329d43`

### Step 1 — Revalidate the reported rollback risk

Before changing the callback, add a spec:

```ruby
expect do
  ActiveRecord::Base.transaction do
    feedback.save!
    raise ActiveRecord::Rollback
  end
end.not_to change(Escalation, :count)
```

Also assert peer feedback priority and `escalation_id` are unchanged.

Because `after_create` runs inside the feedback save transaction, this spec may already pass. If it passes, do **not** move the callback to `after_commit`.

### Step 2 — Harden the real race

The likely real issue is concurrent third/fourth feedbacks racing on the unique index for `(rule_module_id, severity)`.

In `app/services/escalate_feedback.rb`, replace:

```ruby
Escalation.find_or_create_by!(...) { |row| row.priority = Escalation::PRIORITY_ESCALATED }
```

with:

```ruby
escalation =
  Escalation.create_or_find_by!(rule_module: @feedback.rule_module, severity: @feedback.severity) do |row|
    row.priority = Escalation::PRIORITY_ESCALATED
  end
```

If the installed Rails version does not support the desired semantics, rescue `ActiveRecord::RecordNotUnique` once and re-query:

```ruby
begin
  escalation = Escalation.create!(...)
rescue ActiveRecord::RecordNotUnique
  escalation = Escalation.find_by!(rule_module: ..., severity: ...)
end
```

### Step 3 — Make peer writes idempotent

The peer update already writes fixed values. Keep it that way:

```ruby
row.update_columns(
  priority: Escalation::PRIORITY_ESCALATED,
  escalation_id: escalation.id
)
```

Do not increment counters or append collections.

### Step 4 — If `after_commit` is still chosen

Only move to `after_commit on: :create` if a concrete test proves the current callback leaks state. If moved:

- wrap the escalation service in its own transaction
- handle callback failure without leaving the request in a confusing partial state
- verify DatabaseCleaner/RSpec transactional fixtures actually run commit callbacks in this suite

### Acceptance

- A rolled-back feedback creates no escalation state.
- Two concurrent qualifying feedbacks create exactly one escalation.
- Fourth distinct user joins the existing escalation.
- Archived feedback counts but is not updated.

---

## #7 — Model and DB integrity for replacement/module inclusion

**Severity:** 🟡 Medium  
**Difficulty:** Medium–Hard, 3–6h  
**Blame:** initial schema, `8648b30`, `b213a97`

Split into two slices.

## 7a — Model validations

### Red tests

`spec/models/rule_module_spec.rb` or a new spec:

- same-game replacement is valid
- other-game replacement is invalid
- self-replacement is invalid
- missing replacement is valid

`spec/models/rulebook_inclusion_spec.rb` or a new spec:

- module and version in same game is valid
- module and version in different games is invalid

Existing `Feedback` specs should already cover module-not-in-version; add a case where the module belongs to the same game but is not included in that particular version.

### Implementation

`app/models/rule_module.rb`:

```ruby
validate :replacement_belongs_to_same_game

def replacement_belongs_to_same_game
  return if replaced_by.nil?
  errors.add(:replaced_by, "must be another module of this game") if replaced_by.id == id
  if replaced_by.game_project_id != game_project_id
    errors.add(:replaced_by, "must be another module of this game")
  end
end
```

`app/models/rulebook_inclusion.rb`:

```ruby
validate :module_and_version_same_game

def module_and_version_same_game
  return if rule_module.nil? || rulebook_version.nil?
  return if rule_module.game_project_id == rulebook_version.game_project_id

  errors.add(:rule_module, "must belong to the version's game")
end
```

### Acceptance

- Invalid records cannot be saved through ActiveRecord.

## 7b — Database constraints

### Red tests

Use raw SQL in migration/spec examples to bypass model validations:

- insert `rule_modules.replaced_by_id` pointing to another game → fails
- insert self-replacement → fails
- insert feedback whose module is not included in its session version → fails
- insert valid rows → succeeds

### Implementation for `replaced_by`

Add a migration with a trigger/function:

```sql
CREATE OR REPLACE FUNCTION check_rule_module_replacement()
RETURNS trigger AS $$
BEGIN
  IF NEW.replaced_by_id IS NOT NULL THEN
    IF NEW.replaced_by_id = NEW.id THEN
      RAISE EXCEPTION 'a rule module cannot replace itself';
    END IF;

    IF EXISTS (
      SELECT 1
      FROM rule_modules
      WHERE id = NEW.replaced_by_id
        AND game_project_id <> NEW.game_project_id
    ) THEN
      RAISE EXCEPTION 'replacement must belong to the same game';
    END IF;
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER rule_modules_replacement_check
BEFORE INSERT OR UPDATE OF replaced_by_id, game_project_id ON rule_modules
FOR EACH ROW EXECUTE FUNCTION check_rule_module_replacement();
```

### Implementation for feedback-module inclusion

Recommended trigger:

```sql
CREATE OR REPLACE FUNCTION check_feedback_module_in_version()
RETURNS trigger AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM playtest_sessions ps
    JOIN rulebook_inclusions ri
      ON ri.rulebook_version_id = ps.rulebook_version_id
    WHERE ps.id = NEW.playtest_session_id
      AND ri.rule_module_id = NEW.rule_module_id
  ) THEN
    RAISE EXCEPTION 'feedback module is not in this rulebook version';
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER feedbacks_module_in_version
BEFORE INSERT OR UPDATE OF playtest_session_id, rule_module_id ON feedbacks
FOR EACH ROW EXECUTE FUNCTION check_feedback_module_in_version();
```

Alternative: denormalize `rulebook_version_id` into `feedbacks` and use composite foreign keys. That is more schema-heavy and changes more application code, so prefer the trigger unless the course requirements demand FK-only enforcement.

### Migration notes

- Check existing rows before adding triggers. If any invalid rows exist, decide explicitly whether to delete, repair, or fail migration. Do not auto-delete historical feedback.
- Make `down` drop the trigger and function.
- Regenerate `db/schema.rb` by running migrations.
- Confirm `bin/rails db:prepare` works from the schema on a fresh database.

### Acceptance

- Raw SQL cannot violate the invariants.
- Existing features and seeds still pass.
- BR4 historical feedback is unaffected.

---

## #1 — Explicitly serialize publish and re-read the draft

**Severity:** 🟠 High  
**Difficulty:** Hard, 1–2 days  
**Blame:** mixed `6e0bfc1`, `8648b30`, `f216883`

### Goal

Make the publish transaction robust against stale in-memory versions and make serialization per game explicit. Preserve BR2 ordering:

1. lock
2. deprecate/replace
3. stamp older eligible feedback
4. archive previous public
5. publish draft
6. commit or roll back all

### Red tests

Unit/service specs:

- a stale draft object cannot be published twice
- after one request publishes version N, a second request using the old object returns false/422
- failed publish leaves no BR2 stamp and does not archive the current public version
- unique-index conflict is converted to a normal validation failure, not a 500

Concurrency spec:

- two threads attempt to publish two drafts of the same game at the same time
- final database state has exactly one public version
- no failed publish leaves `re_evaluation` stamps
- the test is deterministic; avoid `sleep`-only synchronization

Concurrency specs may need transactional fixtures disabled for that describe block, with explicit cleanup via deletion/truncation. Make sure all threads use separate DB connections.

### Implementation

In `app/services/publish_rulebook_version.rb`:

```ruby
RulebookVersion.transaction do
  game = GameProject.lock.find(@version.game_project_id)

  versions = game.rulebook_versions.lock.load
  fresh_version = versions.detect { |row| row.id == @version.id }

  unless fresh_version&.status == RulebookVersion::STATUS_DRAFT
    @version = fresh_version || @version
    @version.errors.add(:base, "only a draft version can be published")
    raise ActiveRecord::Rollback
  end

  @version = fresh_version

  affected_module_ids = @deprecate_module_ids + @replacements.keys.map { |key| key.to_i }

  deprecate_modules(game, affected_module_ids)
  stamp_re_evaluation(game, affected_module_ids)

  game.rulebook_versions
      .where(status: RulebookVersion::STATUS_PUBLIC)
      .where.not(id: @version.id)
      .update_all(status: RulebookVersion::STATUS_ARCHIVED)

  published = @version.update(status: RulebookVersion::STATUS_PUBLIC)
  raise ActiveRecord::Rollback unless published
end
```

`GameProject.lock.find` is the explicit per-game serialization point. The existing `rulebook_versions.lock.load` can remain because it also protects the set of version rows used by BR2.

Rescue the unique-index conflict outside the transaction:

```ruby
rescue ActiveRecord::RecordNotUnique
  @version.errors.add(:base, "another version was published concurrently")
  false
```

If using `raise ActiveRecord::Rollback` for validation failures, ensure `published` remains `false`.

### Edge cases

- Publishing a non-draft still fails before opening the transaction.
- Invalid deprecations/replacements still fail before opening the transaction.
- Publishing version N when version N-1 is public archives N-1.
- Publishing version N twice is a controlled failure or idempotent false; it must not duplicate BR2 writes.
- BR2 stamps only older versions and only eligible statuses.

### Acceptance

- All Story 1 and BR2 scenarios remain green.
- Concurrency spec passes repeatedly.
- No `re_evaluation` stamp survives a rolled-back publish.

---

## #11 — Verify/fix Puma worker configuration on Render

**Severity:** 🔵 Low  
**Difficulty:** Easy, 20–45 min  
**Blame:** initial `config/puma.rb`, `deb279d` for `render.yaml`

### Current behavior

`config/puma.rb` reads:

```ruby
worker_count = Integer(ENV.fetch("WEB_CONCURRENCY") { 1 })
```

`render.yaml` does not set `WEB_CONCURRENCY`. It may rely on Render injecting it.

### Red check

Before changing code, verify:

- Render's Ruby environment variables for the deployed service
- whether `WEB_CONCURRENCY` is injected automatically
- Puma log output showing worker count

If Render already injects `WEB_CONCURRENCY`, close this as a false positive and record that in the work log.

### Implementation if not injected

Option A — set it in `render.yaml`:

```yaml
envVars:
  - key: WEB_CONCURRENCY
    value: "2"
```

Option B — map Render's `WEB_CONCURRENCY_METHOD` in `config/puma.rb`:

```ruby
worker_count =
  Integer(ENV.fetch("WEB_CONCURRENCY") {
    ENV["WEB_CONCURRENCY_METHOD"] == "standard" ? 2 : 1
  })
```

Do not choose the mapping until the actual Render semantics are verified.

### Acceptance

- Health check `/up` still works.
- Puma starts the expected number of workers.
- The work log records whether this was a fix or a false positive.

---

## #9 — Write the real README

**Severity:** 🟡 Medium / Blocked  
**Difficulty:** Medium, 2–4h once information exists  
**Blame:** initial scaffold

### Blocking inputs

Do not start final wording until these are known:

- deployed URL
- final submitted commit SHA
- GitHub Actions URL for that SHA
- known limitations
- confirmation of AI tools used
- confirmation of reused material

### Required content

From `docs/refined_proposal.md` section 8, include:

- both team members
- Option F
- features actually implemented
- known limitations
- Ruby and Rails versions
- setup
- `bin/rails db:prepare`
- `bin/rails db:seed`
- server command
- test commands
- coverage command
- deployed URL
- demo account table
- CI URL for the submitted SHA
- BR1 red and green SHAs:
  - red: `803628e`
  - green: `33179ca`
- GitHub URL and exact commit SHA
- reused material:
  - Rails application template
  - Devise
  - Cucumber
  - RSpec
  - SimpleCov
- AI tools used

### Accuracy rules

- Do not cite an Actions URL for an unpushed commit.
- Do not invent a deployed URL.
- Do not include student IDs.
- Use only SHAs that exist locally or remotely.
- If the README cites the combined coverage number, run `bundle exec rake test:all` immediately before writing it.

### Acceptance

- README matches section 8 of the spec.
- No invented facts.
- Student IDs remain absent.

---

# Verification checklist for the full program

Run after all slices:

```bash
bin/rspec
bundle exec cucumber
bundle exec rake test:all
```

Expected based on the review baseline and intended fixes:

- RSpec: all examples green
- Cucumber: all scenarios green
- `test:all`: exits 0 and reports at least 80% combined `app/` line coverage

Also record:

```bash
git status --short
git log --oneline -n 20
```

Do not push unless explicitly requested.

---

# Work-log entry template

Append one entry per slice:

```markdown
## YYYY-MM-DD — Fix <issue #>: <short title>

Requested work: ...

Red commit: `<sha>` — message.
Green commit: `<sha>` — message.
Pushed: no / yes, to <remote>.

Files changed:
- ...

Why:
- ...

Commands run:
- `bin/rspec spec/...`: ...
- `bundle exec cucumber features/...`: ...
- `bin/rspec`: ...
- `bundle exec cucumber`: ...
- `bundle exec rake test:all`: ...

Checks skipped:
- ...

Left undone:
- ...
```

If no commit was created, write:

```markdown
Commit SHA: none (no commit created for this documentation slice).
Pushed: no.
```

---

# Appendix A — Blame summary

| # | Blame / introducing commit | Notes |
| :-: | :--- | :--- |
| 1 | `6e0bfc1`, `8648b30`, `f216883` | Original transaction/locking, then BR2 writes, then draft guard |
| 2 | `8648b30` | `map(&:to_i)` and BR2 module handling |
| 3 | `e329d43` | Callback and escalation service |
| 4 | `f216883` | Malformed option labels added with filter hardening |
| 5 | `6e0bfc1` | Draft creation flow |
| 6 | `e329d43`, `f216883` | Raw game filters |
| 7 | initial schema, `8648b30`, `b213a97` | Base tables, replacement column, model-only feedback check |
| 8 | `5ec6e18` | Coverage reporting implementation |
| 9 | initial scaffold | README never updated |
| 10 | initial scaffold, `803628e` | CI test steps, no coverage step added |
| 11 | initial scaffold, `deb279d` | Puma config and Render update |
| 12 | `6e0bfc1` | Draft form and failed-render path |
| 13 | `5ec6e18` | SimpleCov wiring |

---

# Appendix B — Out of scope

This plan does not cover the separate personal-data/secret cleanup items raised after the review:

- rotating the old Rails master key
- rewriting Git history to remove the old master key or personal author email
- configuring future commits with the GitHub no-reply email
- auditing ignored local logs/caches/databases

Those require explicit approval before any destructive Git operation.

## Implementation status after the code-review fixes

The feasible fixes from this plan were implemented test-first on 2026-12-01. Findings #1–#6, #8, #10, #12, and #13 are complete. Finding #7a (model validations) is complete. Finding #3 was revalidated without changing the escalation callback: rollback and race checks already passed. Finding #5 was covered by the draft-creation slice.

Remaining items, updated 2026-12-02:

- #7b triggers stay declined. `schema.rb` cannot reload plpgsql triggers through `db:schema:load`. On 2026-12-02 the schema gained the constraints it can keep: a case-insensitive unique studio name, a unique `(game_project_id, version_number)`, check constraints, non-null columns, and `escalations.priority` default 1. Model validations cover the same fields. The `update_all` / `update_column` calls stay inside the Rails services because BR2, BR3, and BR4 require that ordering.
- #9: `README.md` now has the section 8 contents that are known. It cites the BR1 SHAs, the demo accounts, Ruby 3.3.8, Rails 7.1.6, and the CI run for `9fd01b1`. It does not invent a deployed URL or an Actions URL for an unpushed commit.
- #11: `render.yaml` sets `WEB_CONCURRENCY` to `1`. That value has not been verified inside Render, and this tree has not been deployed.

This file is included in the final documentation commit alongside the work-log correction.
