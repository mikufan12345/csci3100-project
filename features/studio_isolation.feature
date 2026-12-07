Feature: Studio isolation
  A user can only ever see or touch records belonging to their own studio,
  and can only perform the actions their role permits. Records outside the
  user's studio are indistinguishable from nonexistent ones (404, never a
  403 that leaks their existence).

  Background:
    # alice = admin of Studio A, bob = admin of Studio B, carol = playtester in Studio A
    Given the studio "Neon Dice Co." exists
    And the studio "Dragon's Lair Designs" exists
    And an admin "alice@example.com" in the studio "Neon Dice Co."
    And an admin "bob@example.com" in the studio "Dragon's Lair Designs"

  Scenario: An admin only sees their own studio's games
    Given the studio "Neon Dice Co." has a game "Gloomhaven Remix"
    And the studio "Dragon's Lair Designs" has a game "Lorebreakers"
    When alice signs in and visits the games page
    Then she sees "Gloomhaven Remix"
    And she does not see "Lorebreakers"

  Scenario: A foreign studio's game is indistinguishable from nonexistent
    Given the studio "Dragon's Lair Designs" has a game "Lorebreakers"
    When alice signs in and visits that game's page
    Then the response is a 404

  Scenario: A playtester cannot create games
    Given a playtester "carol@example.com" in the studio "Neon Dice Co."
    When carol signs in and tries to create a game
    Then the response is a 403

  Scenario: A studio admin can create a game in their own studio
    When alice signs in and creates the game "Kaiju Dice"
    Then the studio "Neon Dice Co." lists a game "Kaiju Dice"

  Scenario: A blank game title is rejected
    When alice signs in and creates the game ""
    Then the studio "Neon Dice Co." does not list a game ""

  Scenario: A studio admin renames a game in their studio
    Given the studio "Neon Dice Co." has a game "Gloomhaven Remix"
    When alice signs in and renames "Gloomhaven Remix" to "Gloomhaven Revised"
    Then the studio "Neon Dice Co." lists a game "Gloomhaven Revised"
    And the studio "Neon Dice Co." does not list a game "Gloomhaven Remix"

  Scenario: A blank rename is rejected
    Given the studio "Neon Dice Co." has a game "Gloomhaven Remix"
    When alice signs in and renames "Gloomhaven Remix" to ""
    Then the response is a 422
    And the studio "Neon Dice Co." lists a game "Gloomhaven Remix"

  Scenario: A playtester cannot rename a game
    Given a playtester "carol@example.com" in the studio "Neon Dice Co."
    And the studio "Neon Dice Co." has a game "Gloomhaven Remix"
    When carol tries to rename "Gloomhaven Remix" to "Stolen Title"
    Then the response is a 403
    And the studio "Neon Dice Co." lists a game "Gloomhaven Remix"

  Scenario: An admin cannot rename another studio's game
    Given the studio "Dragon's Lair Designs" has a game "Lorebreakers"
    When alice tries to rename "Lorebreakers" to "Taken"
    Then the response is a 404
    And the studio "Dragon's Lair Designs" lists a game "Lorebreakers"

  Scenario: A studio admin adds a module and renames it
    Given the studio "Neon Dice Co." has a game "Gloomhaven Remix"
    When alice signs in and adds the module "Combat" to "Gloomhaven Remix"
    Then "Gloomhaven Remix" includes the module "Combat"
    When alice signs in and renames the module "Combat" of "Gloomhaven Remix" to "Melee"
    Then "Gloomhaven Remix" includes the module "Melee"
    And "Gloomhaven Remix" does not include the module "Combat"

  Scenario: A blank module title is rejected
    Given the studio "Neon Dice Co." has a game "Gloomhaven Remix"
    When alice signs in and adds the module "" to "Gloomhaven Remix"
    Then the response is a 422
    And she sees "Title can't be blank"

  Scenario: A playtester cannot add a module
    Given a playtester "carol@example.com" in the studio "Neon Dice Co."
    And the studio "Neon Dice Co." has a game "Gloomhaven Remix"
    When carol tries to add the module "Sneaky" to "Gloomhaven Remix"
    Then the response is a 403
    And "Gloomhaven Remix" does not include the module "Sneaky"

  Scenario: An admin cannot add a module to another studio's game
    Given the studio "Dragon's Lair Designs" has a game "Lorebreakers"
    When alice tries to add the module "Taken" to "Lorebreakers"
    Then the response is a 404
    And "Lorebreakers" does not include the module "Taken"

  Scenario: Game search stays inside the studio and filters by title
    Given the studio "Neon Dice Co." has a game "Gloomhaven Remix"
    And the studio "Neon Dice Co." has a game "Quiet Dice"
    And the studio "Dragon's Lair Designs" has a game "Lorebreakers"
    When "alice@example.com" searches games for "Quiet"
    Then she sees "Quiet Dice"
    And she does not see "Gloomhaven Remix"
    And she does not see "Lorebreakers"