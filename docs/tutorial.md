# How to use the playtesting platform

A full walkthrough of the tabletop playtesting app. Follow it from top to bottom on a seeded local database. Every screen, role, and business rule is used at least once. Button names and sentences below are the ones the app shows.

The build rules live in `docs/refined_proposal.md`. This file is the operator's script, not a second specification.

## Before you start

The app is a local course demo. No deployed address is recorded in the README. Synthetic studios only. Every signed-in page carries the line "Course demonstration. Synthetic data only."

Ruby 3.3.8 has to be ahead of any older Ruby on `PATH`. PostgreSQL 16 has to be running on `localhost`. Then, from the project directory:

```
bin/rails db:prepare
bin/rails db:seed
bin/rails s
```

`bin/dev` starts the same server through the Procfile. Open `http://127.0.0.1:3000`.

`db:seed` is safe to run again. It finds or creates the two studios, six accounts, two games, four modules, and one public version per game. It does not create feedback, and it does not delete feedback you already saved. The steps below match a seeded database that has no feedback yet. Older notes, if you have any, stay in the lists next to the ones you add here.

A quick liveness check, separate from the product, is `http://127.0.0.1:3000/up`. A running app answers HTTP 200.

## Accounts

The password for every seeded account is `PlaytestDemo!2026`. Use that same password for the extra accounts this script asks you to register.

| Email | Studio | Role | What this script uses them for |
|---|---|---|---|
| neon-admin@example.com | Neon Dice Co. | studio admin | Games, modules, drafts, publish, escalation report |
| neon-play@example.com | Neon Dice Co. | playtester | Sessions, feedback, the short-session gate |
| neon-arbiter@example.com | Neon Dice Co. | arbiter | A second playtester's notes, then triage |
| dragon-admin@example.com | Dragon's Lair Designs | studio admin | The other studio |
| dragon-play@example.com | Dragon's Lair Designs | playtester | Seeded only. Not required in the clicks below |
| dragon-arbiter@example.com | Dragon's Lair Designs | arbiter | Seeded only. Not required in the clicks below |
| atelier-admin@example.com | Tutorial Atelier | studio admin | You create this. Founding a studio |
| atelier-play@example.com | Tutorial Atelier | playtester, then arbiter, then playtester | You create this. Joining and role changes |
| neon-guest@example.com | Neon Dice Co. | playtester | You create this. The fourth distinct Combat report |

A person belongs to one studio. The first account to register a studio name becomes its admin. A later account with that name, in any mix of capitals, joins as a playtester. The sign-up form has no role field.

## What each role can open

The header shows the signed-in email and **Sign out**.

| Header link | Playtester | Arbiter | Studio admin |
|---|---|---|---|
| Games | yes | yes | yes |
| Feedback triage | no | yes | yes |
| Escalations | no | no | yes |
| New game | no | no | yes, on the Games page |

Hiding a link is not the rule. The server still answers. A playtester who opens `/feedbacks` or `/escalations` gets a plain page that says `forbidden` (HTTP 403). An arbiter who opens `/escalations` or `/game_projects/new` gets the same. A game, version, session, or note from the other studio is a plain page that says `not found` (HTTP 404). The page does not say whether that record exists.

Anyone signed in can log a session and submit feedback on their studio's public rulebook, including the admin and the arbiter. That is how three different people can report the same module.

## 1. The guest page

Open `http://127.0.0.1:3000` while signed out.

The page title area says **Games**. The card says "You are not signed in." and offers **Sign in**. No game titles are listed. There is no search box.

Click **Sign in**. The address is `/users/sign_in`. The heading is **Log in**. The fields are Email, Password, and a Remember me checkbox. **Log in** submits the form. Under the form, **Sign up** and **Forgot your password?** are links.

**Forgot your password?** opens a Devise form titled "Forgot your password?" with an email field and **Send me password reset instructions**. This project does not configure a mailbox, and development does not raise when delivery fails, so that message is not something you can open. Leave the seeded password in place.

## 2. Sign in, Remember me, and sign out

On **Log in**, enter `neon-admin@example.com` and `PlaytestDemo!2026`. Leave Remember me unchecked for this pass. Click **Log in**.

The flash says "Signed in successfully." The Games page says "Signed in to Neon Dice Co." The header shows the admin email, **Games**, **Feedback triage**, **Escalations**, and **Sign out**.

Click **Sign out**. The flash says "Signed out successfully." You are back on the guest Games page.

Sign in once more as the same admin. On a later visit you can tick Remember me if you want the browser to keep the session. The rest of this script signs people in and out by hand so each role is obvious.

A wrong password stays on the log-in form with Devise's invalid-email-or-password alert. The app does not say which of the two was wrong.

## 3. Search the studio's games

Stay as `neon-admin@example.com`.

The Games page lists **Gloomhaven Remix** only. Dragon's Lair's game is absent.

In **Search games**, type `gloom` and click **Search**. Gloomhaven Remix remains. The match ignores case and matches the middle of a title.

Search `lore`. The page says "No games yet." Lorebreakers belongs to the other studio, so this studio's search cannot show it.

Clear the box and click **Search** again. Gloomhaven Remix returns. An empty search lists every game in the signed-in studio, in title order.

## 4. Found a studio, then join it

Sign out. On the log-in page, click **Sign up**. The fields are Email, Studio name, Password (6 characters minimum), and Password confirmation. There is no role control. Click **Sign up** only after both password fields match.

Register:

- Email: `atelier-admin@example.com`
- Studio name: `Tutorial Atelier`
- Password: `PlaytestDemo!2026`

The flash says "Welcome! You have signed up successfully." Games says "Signed in to Tutorial Atelier" and "No games yet." The header has **Games**, **Feedback triage**, and **Escalations**, because this account founded the studio and is its admin. The roster under **Studio members** shows `atelier-admin@example.com` with a pill that says `studio admin`. There is no role menu on your own row.

Sign out. Sign up again:

- Email: `atelier-play@example.com`
- Studio name: `tutorial atelier`
- Password: `PlaytestDemo!2026`

The different capitals still match the existing studio. This account is a playtester. Games lists no **New game** button, and the header has **Games** only. The studio name on the page is the stored name, Tutorial Atelier.

Sign out. Sign in as `atelier-admin@example.com`.

**Studio members** now lists both addresses. The founder's row is the `studio admin` pill. The other row has a **Role** menu whose only choices are `playtester` and `arbiter`, and a **Save role** button. Choose `arbiter` and click **Save role**. The browser returns to Games. Open the roster again. The second member's menu now shows `arbiter`.

Sign out. Sign in as `atelier-play@example.com`. The header now includes **Feedback triage**. **Escalations** and **New game** stay absent. Open `/escalations` directly. The page says `forbidden`.

Sign out. Sign in as the founder again. Set `atelier-play@example.com` back to `playtester` and click **Save role**.

The admin cannot promote anyone to a second studio admin, and cannot change the pill on their own row. Those choices are not in the form.

You can leave Tutorial Atelier here. The rest of the script returns to Neon Dice Co. These two accounts remain in the database.

## 5. Create a game, name its modules, and save a draft

Sign in as `neon-admin@example.com`. Click **New game**.

The heading is **New game**. The field is Title. Click **Create game** with the box empty. The form stays up and says "Title can't be blank".

Enter `Lantern Run` and click **Create game**. The flash says "Game created." You are on the Lantern Run page. There is no **Public rulebook** section yet, because a new game has no public version and nobody can log a session against it.

**Game title** holds the current name. Clear it and click **Rename game**. The page reports "Title can't be blank". Type `Lantern March`, click **Rename game**, and read the flash "Game renamed." Type `Lantern Run` again and rename it back, so later searches still match this script.

**Modules** starts empty. Click **Add module** with an empty **Module title**. The page says "Title can't be blank". Enter `Travel` and click **Add module**. A card appears with **Name for Travel** and **Rename Travel**. Change the name to `Journey` and click **Rename Travel**. The card's button becomes **Rename Journey**.

**Draft** asks for a **Summary** and one checkbox per module. Click **Save draft** with both empty. The page lists "Summary can't be blank" and "select at least one module belonging to this game". The checkbox does not stay ticked after that failure, so tick it again.

Enter this summary:

```
Carry the lantern between camps.
```

Tick **Journey**. Click **Save draft**. The page gains a card **Draft 1** with that summary, a **Deprecate Journey** checkbox, a **Replacement for Journey** menu (only `none`, because the game has no other module), and **Publish version 1**. The public rulebook is still absent. Saving a draft does not publish it.

The version number is assigned for you. It is one higher than the highest number already stored for that game. Two people saving a draft at the same moment can collide. The one who loses sees "that version number was just saved; reload and try again".

## 6. Publish the first rulebook

On **Draft 1**, leave **Deprecate Journey** unticked and **Replacement for Journey** on `none`. Click **Publish version 1**.

**Draft 1** disappears. **Public rulebook** shows "Carry the lantern between camps." and a Journey chip. **Log a session** appears, with the line "Feedback needs at least 30 minutes and 2 scenarios."

A game has one public version. Publishing is the act that puts this draft into that slot. There was no previous public version to archive.

Save a second draft on the same game so a draft can sit beside a public book. Summary:

```
A later route.
```

Tick **Journey**. Click **Save draft**. **Draft 2** appears. **Public rulebook** still shows the lantern sentence. Leave Draft 2 unpublished for the rest of the script.

Sign out. Sign in as `neon-play@example.com`. Open **Lantern Run**. You see the public summary and Journey. You do not see "A later route." The playtester page has no draft card, no module editor, and no publish button. **Log a session** is present. Do not file a note on Lantern Run. The feedback steps use Gloomhaven Remix so the seeded modules are the ones in the story.

Go back to **Games**. Lantern Run and Gloomhaven Remix are both listed. Search `lantern` and only Lantern Run remains.

## 7. A session that is too short to accept feedback

Open **Gloomhaven Remix** as `neon-play@example.com`.

**Public rulebook** shows "Neon Dice Co.'s current public rules." and chips for Combat and Magic. That text is version 1. Drafts and archived books are not printed on this card.

**Log a session** always shows "Feedback needs at least 30 minutes and 2 scenarios." The comment box is closed until your latest saved session on this public version meets both numbers.

Log a short session:

- Playtime minutes: `10`
- Scenarios completed: `0`
- Click **Log session**

The card adds "This session is 10 minutes and 0 scenarios." and both of these lines:

- Playtime must be at least 30 minutes.
- At least 2 scenarios must be completed.

**Submit feedback** is not on the page. The short session itself was saved.

Log the next session on the same page:

- Playtime minutes: `30`
- Scenarios completed: `1`
- Click **Log session**

The card says "This session is 30 minutes and 1 scenario." and "At least 2 scenarios must be completed." The playtime line is gone, because 30 minutes is enough. One scenario is not. The comment box stays closed. The word is "scenario" when the count is 1, and "scenarios" otherwise.

A negative playtime is rejected and is not saved. The message is "Playtime minutes must be greater than or equal to 0". The same rule applies to scenarios. The comment box stays closed on that failed save.

The form always talks about your latest session on the current public version. A good session logged earlier does not keep the box open after a later short one.

## 8. Submit feedback

Log a session that passes the gate:

- Playtime minutes: `40`
- Scenarios completed: `2`
- Click **Log session**

**Submit feedback** opens. The standing 30-minute line remains. The failure list is gone. The fields are **Rule module** (Combat or Magic, the modules in this public version), **Severity** (`low`, `medium`, `high`), and **Comments**.

Click **Submit feedback** with an empty comment. The page says "Comments can't be blank" and keeps the rest of the page, including **Your feedback** if you already have notes. Nothing is stored for the blank comment.

Fill the form:

- Rule module: `Combat`
- Severity: `high`
- Comments: `The combat round runs too long.`
- Click **Submit feedback**

**Your feedback** lists that sentence as a link, with two pills: `unreviewed` and `high`. The pills are not part of the link. Click the sentence.

The note page is headed **Feedback**. It shows the sentence, Module Combat, Game Gloomhaven Remix, Version `1 (public)`, Status `unreviewed`, Severity `high`, and Logged by `neon-play@example.com`. A playtester does not see a verdict form.

Go back to the game and submit a second note on the same session:

- Rule module: `Magic`
- Severity: `low`
- Comments: `The spell list is clear.`

**Your feedback** lists both notes, newest first. Each row has its own status and severity. Both are `unreviewed`.

Sign out and sign in as `neon-arbiter@example.com`. Open Gloomhaven Remix. **Your feedback** does not contain the playtester's sentences. Each person sees only their own notes on the game page.

As the arbiter, log 35 minutes and 2 scenarios, then submit two notes:

- Combat, `high`, `The armor check fails twice.`
- Combat, `medium`, `The medium armor note matches the book.`

Sign out. Sign in as `neon-admin@example.com`. Admins use the same session card. Log 45 minutes and 3 scenarios, then submit:

- Combat, `high`, `The third seat confirms the armor miss.`

That third distinct person, on Combat at high severity, is the escalation in the next section. Do the triage verdicts after you have seen the report, so the notes are still `unreviewed` when you first open the default triage list.

## 9. The escalation report

Stay as `neon-admin@example.com`. Click **Escalations**.

The heading is **Escalation report**. The filter is **Game**, defaulting to `all games`, and the button is **Filter**. The table columns are Module, Severity, Game, Priority, and Playtesters.

One row is present:

- Module: Combat
- Severity: `high`
- Game: Gloomhaven Remix
- Priority: `escalated`
- Playtesters: `3`

The medium Combat note and the Magic note did not count. The same person filing three notes would not count as three playtesters. A second escalation row is not created for the same module and severity.

Choose **Gloomhaven Remix** and click **Filter**. The Combat row remains. Choose **Lantern Run** and click **Filter**. The page says "No escalations." Lantern Run has no matching reports.

There is no way to type a priority on the feedback form. A new note starts at `normal`. Only this rule raises it to `escalated`, and only from normal to escalated.

## 10. A fourth playtester joins the same escalation

Sign out. Sign up:

- Email: `neon-guest@example.com`
- Studio name: `Neon Dice Co.`
- Password: `PlaytestDemo!2026`

You land as a playtester in Neon Dice Co. Open Gloomhaven Remix, log 50 minutes and 2 scenarios, and submit:

- Combat, `high`, `A later playtester joins the same escalation.`

Sign out. Sign in as `neon-admin@example.com`. Open **Escalations** and filter to Gloomhaven Remix. The same Combat / `high` row is still the only row. Playtesters is now `4`. Priority stays `escalated`.

## 11. Triage

Sign out. Sign in as `neon-arbiter@example.com`. Click **Feedback triage**.

The heading is **Feedback**. The lede names Neon Dice Co. Four filters share one **Filter** button:

- **Status.** The page opens on `unreviewed`. `all statuses` lists every status. The other values are `unreviewed`, `valid_bug`, `working_as_intended`, and `re_evaluation`.
- **Severity.** `any severity`, or `low`, `medium`, `high`.
- **Priority.** `any priority`, or `normal`, `escalated`.
- **Game.** `all games`, or one game from this studio.

The table columns are Comments, Module, Game, Status, Severity, Priority, and Version. Comments are the link. An empty result says "No feedback".

On the default unreviewed list, these six notes from this script are all still waiting:

- The combat round runs too long.
- The spell list is clear.
- The armor check fails twice.
- The medium armor note matches the book.
- The third seat confirms the armor miss.
- A later playtester joins the same escalation.

Set the filters and click **Filter** after each change:

- Status `all statuses`. The same notes remain, because nothing has a verdict yet.
- Severity `high`. The medium note and "The spell list is clear." drop out.
- Priority `escalated`, status `all statuses`, severity `any severity`. Four Combat `high` notes are listed: the playtester's, the arbiter's, the admin's, and the guest's. All four people reported Combat at high, so each of those notes is `escalated`. "The medium armor note matches the book." and "The spell list is clear." stay `normal` and drop out of this filter.
- Game **Lantern Run**, status `all statuses`, other filters cleared to "any". The page says "No feedback".

Set Status back to `all statuses`, Severity to `any severity`, Priority to `any priority`, and Game to `all games`. Click **Filter**.

Open `The medium armor note matches the book.` The verdict card has **Status** with "— choose a verdict —", `valid_bug`, and `working_as_intended`. There is no comment box, no severity menu, and no priority menu. `re_evaluation` is not a choice. Choose `working_as_intended` and click **Set verdict**. The browser returns to Gloomhaven Remix.

Open **Feedback triage** again, find `The third seat confirms the armor miss.`, and set `valid_bug`.

Leave these notes untouched:

- `The combat round runs too long.` stays `unreviewed`
- `The armor check fails twice.` stays `unreviewed`
- `The spell list is clear.` stays `unreviewed`
- `A later playtester joins the same escalation.` stays `unreviewed`

Sign out. Sign in as `neon-play@example.com`. Open Gloomhaven Remix. **Your feedback** still shows only your two sentences. "The combat round runs too long." is still `unreviewed` and `high`. Open it. The sentence is unchanged.

Copy the address of that note. Sign out, sign in as `neon-arbiter@example.com`, and paste the address. The arbiter can read it, and can see **Logged by** `neon-play@example.com`. Sign out, sign in as `neon-admin@example.com`, and paste it again. The admin can read it too.

From the arbiter's triage table, copy the address of `The armor check fails twice.` Sign in as `neon-play@example.com` and paste that address. The page says `not found`. A playtester cannot read another playtester's note.

As `neon-play@example.com`, open `/feedbacks`. The page says `forbidden`.

## 12. Publish a new version that retires Combat

Sign in as `neon-admin@example.com`. Open Gloomhaven Remix.

Under **Modules**, add `Loot`.

Under **Draft**, enter:

```
Combat is retired. Loot joins the current book.
```

Tick **Magic** and **Loot**. Leave **Combat** unticked. Click **Save draft**. The new card is **Draft 2**, because version 1 is already the public book. Lantern Run's Draft 2 is a different game and is unaffected.

On Gloomhaven's **Draft 2**:

- Tick **Deprecate Combat**.
- Set **Replacement for Combat** to `Magic`.
- Leave every other deprecate box unticked, and leave every other replacement on `none`.
- Click **Publish version 2**.

**Public rulebook** now shows "Combat is retired. Loot joins the current book." The chips are Magic and Loot. Combat is no longer in the current book, so new feedback on this version cannot choose Combat. The old notes stay attached to version 1.

What the publish did, in one step:

1. Marked Combat deprecated and recorded Magic as its replacement.
2. Stamped eligible Combat notes on older versions as `re_evaluation`. Eligible means the note was `unreviewed` or `valid_bug`. `working_as_intended` is left alone. An existing `re_evaluation` is left alone. The comment text is left alone.
3. Archived version 1.
4. Made Draft 2 the public version.

Ticking **Deprecate**, or choosing a replacement other than `none`, is what makes a module part of that stamp. A module with neither is not restamped. Magic was included in the new book and was not deprecated, so Magic notes keep their status. They are still frozen, because their version was archived.

The replacement menu only lists other modules of this game. A module cannot replace itself.

Sign out. Sign in as `neon-play@example.com` and open the two notes from **Your feedback**:

- "The combat round runs too long." is now `re_evaluation` and `high`. Version reads `1 (archived)`. The page says "This feedback is read-only: its rulebook version is archived."
- "The spell list is clear." is still `unreviewed` and `low`. It is also read-only, because version 1 is archived. Publish did not restamp it.

Sign in as `neon-arbiter@example.com` and open the medium note. Status is still `working_as_intended`. The verdict form is gone, replaced by the same read-only line.

Open the admin's note "The third seat confirms the armor miss." It was `valid_bug`, so it is now `re_evaluation`. Priority on the triage table is still `escalated` for the Combat `high` notes. Archiving does not rewrite that priority, and it does not remove the escalation.

As the admin, open **Escalations**. Combat / `high` is still one row, and Playtesters is still `4`. Archived notes count toward that number.

Filter triage to status `re_evaluation`. Four Combat notes are there: the playtester's, the arbiter's high note, the admin's, and the guest's. The medium note is absent because `working_as_intended` was left as it was. "The spell list is clear." is absent because Magic was not deprecated. The default unreviewed list now holds that Magic note and "The loot table is readable."

On the new public book, log 40 minutes and 2 scenarios as `neon-play@example.com` and submit:

- Rule module: `Loot`
- Severity: `low`
- Comments: `The loot table is readable.`

**Your feedback** shows the new note as `unreviewed` on the current book, and the older notes with the statuses from the publish. The comment box is offered because this latest session meets the gate.

## 13. The other studio

Sign in as `dragon-admin@example.com`. Games lists **Lorebreakers** only. Open it. The public summary is "Dragon's Lair Designs' current public rules." The chips are Heist and Siege. Nothing from Neon Dice Co. is on the page. Copy the address of this game from the browser.

Sign out. Sign in as `neon-play@example.com`. Paste that address. The page says `not found`. Search `lore` on Games. The empty state says "No games yet."

Dragon's accounts use the same password. Their triage and escalation screens work the same way and stay empty until someone in that studio submits feedback. You do not need to repeat the whole script there.

## 14. Reading a version by its address

The game page offers the public summary only. A separate page shows one version's summary and module chips for any version in your studio: draft, public, or archived. The screens do not link to it. The address is `/rulebook_versions/` followed by that version's id. Anyone signed in to the same studio can open it. The other studio's id is `not found`.

Use it if you need to read "A later route." on Lantern Run, or the retired Neon summary, after the game page has moved on. The playtester still cannot publish, and still cannot log a session against a draft or an archived version. Logging is posted only from the public card.

## 15. Correcting a session when the screens offer no form

**Log a session** always creates a new row. It does not edit an older one. There is no edit button.

The server does accept a correction of `playtime_minutes` and `scenarios_completed` on a session, from that session's owner or from a studio admin, while two things are still true: the rulebook version is public, and that session has no feedback yet. After the first note is saved, both numbers are frozen, so the 30-minute and 2-scenario gate cannot be rewritten underneath the note. After the version is archived, the numbers are frozen for every role, even if the session never received feedback.

The verdict form is the only edit the interface offers, and it changes status alone, and only while the version is public, and only to `valid_bug` or `working_as_intended`.

## 16. Where each rule shows up

| Rule | What you should have seen |
|---|---|
| Membership | Tutorial Atelier's founder is admin. `tutorial atelier` joined as playtester. The admin switched that member to arbiter and back. Neon guest joined Neon Dice Co. as a playtester. |
| Story 1 | Lantern Run was created, renamed, given Journey, drafted, and published. A later draft stayed a draft beside the public book. Gloomhaven's second publish archived version 1. |
| Story 2 | The playtester read only the public summary, logged a session, and submitted a note tied to that version. Another playtester's sentence was `not found`. |
| Story 3 | The arbiter filtered the studio list and set two verdicts. The comment text did not change. The playtester's triage address was `forbidden`. |
| 30 minutes and 2 scenarios | 10 minutes and 0 scenarios, then 30 minutes and 1 scenario, kept the comment box closed and named only the missed requirement. 40 minutes and 2 scenarios opened it. The short sessions stayed saved. |
| Re-evaluation | Deprecating Combat and replacing it with Magic stamped older `unreviewed` and `valid_bug` Combat notes as `re_evaluation`. The `working_as_intended` medium note stayed. The Magic note stayed `unreviewed`. |
| Escalation | The third distinct Combat `high` playtester created one escalated row. The fourth raised Playtesters from 3 to 4 and did not add a row. |
| Archived notes | After publish, version 1 notes lost the verdict form and gained the read-only line. The escalation row still counted them. |
| Studio wall | Lorebreakers was invisible in Neon's list and `not found` by a pasted address. |

## If you get lost

Sign out, sign in as the account named in that section, and open **Games**. The studio name under the heading tells you which tenant you are in.

Fresh feedback will not appear for a studio that has not clicked through sections 7 to 12. The seed never inserts notes.

Lantern Run, Tutorial Atelier, `atelier-admin@example.com`, `atelier-play@example.com`, and `neon-guest@example.com` are leftovers of this script. Re-running `db:seed` does not remove them. A second pass through the script adds more sessions and notes beside the first ones. The escalation count climbs only when a new person reports the same module at the same severity.
