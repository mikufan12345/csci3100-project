Feature: Create rule modules
  A studio admin can add named rule modules to a game so that drafts,
  rulebooks and feedback all have something to refer to. A brand-new game
  starts with no modules; the admin adds them from the game page.

  Background:
    Given the studio "Neon Dice Co." exists
    And the studio "Dragon's Lair Designs" exists
    And an admin "alice@example.com" in the studio "Neon Dice Co."
    And an admin "bob@example.com" in the studio "Dragon's Lair Designs"
    And a playtester "carol@example.com" in the studio "Neon Dice Co."
    And the studio "Neon Dice Co." has a game "Gloomhaven Remix"
    And the studio "Dragon's Lair Designs" has a game "Lorebreakers"

  Scenario: An admin creates a module on their own game
    When alice signs in and submits a module "Combat" on "Gloomhaven Remix"'s page
    Then the game "Gloomhaven Remix" lists the module "Combat"
    And she sees "Combat"

  Scenario: A blank module title is rejected
    When alice signs in and submits a module "" on "Gloomhaven Remix"'s page
    Then the game "Gloomhaven Remix" does not list a module ""
    And the response is a 422
    And she sees "Title can't be blank"

  Scenario: A playtester cannot create a module
    When carol signs in and adds a module "Sneaky" to "Gloomhaven Remix"
    Then the response is a 403
    And the game "Gloomhaven Remix" does not list a module "Sneaky"

  Scenario: A foreign studio's game is indistinguishable from nonexistent
    When alice signs in and adds a module "Heist" to "Lorebreakers"
    Then the response is a 404
    And the game "Lorebreakers" does not list a module "Heist"
