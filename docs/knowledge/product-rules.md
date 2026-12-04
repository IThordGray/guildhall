# Product rules

What must stay true, whatever the code looks like. Only rules a reader couldn't work out from the
code, or could break without noticing. **Where the code and a rule disagree, the code is wrong.**

A change that adds or changes a rule says so in its spec or brief; the manager edits this file when
it merges. Screens and wording live in the code.

## Time

- Progress runs on wall-clock time, open or closed. Up to 3 hours away gives the same result as
  watching. A longer absence settles everything before its last 3 hours at once: parties out come
  home, each party on Quests earns the expected gold, XP, reputation, tries and loot of the quests the board would
  offer it and its mode takes, and each party on Explore those of the floor runs it would make, with
  the exploring, materials, floors opening and clear bonus they bring (loot is sold by the Storeroom's rules or a full stash, as a return's is), everyone
  ends that part home and healed, and the board is drawn fresh from saved state. Level-ups apply
  inside that part as it goes, chunk by chunk, each party choosing again with its new stats and whenever a floor opens or is
  cleared, so
  the averages keep tracking what watching would give. Parties exploring together share the floors
  they take, each holding every floor its rank allows for an equal share of the time, as they trade them in play.
  The last 3 hours then play out as watching.
- Every timer and outcome is computed from saved state and timestamps, never accumulated frame by
  frame, so a server could recompute it later.
- A device clock set backwards never removes progress.

## Screen

- Four tabs, Desk | Hall | Work | People. The game opens on the Desk. Work shows the quest board,
  and once the labyrinth is open a Board | Labyrinth switch on each of its screens; People is the
  roster.
- The Desk opens with Since you last looked: what changed since the player last left the Desk or the
  app, or made a decision on it (gold held, quests and expeditions home, floors explored, items
  sold, level-ups of those still in the guild), a line only for what changed, hidden when nothing
  did. Its title gives the time since: minutes and seconds under an hour, then "8h 12m", then
  "3d 4h". What they last saw is saved with the game; a save without it starts from load.
- Portrait 9:16 and landscape, picked by the window's shape. Gold and how many parties are out are
  always on screen: in portrait in the top bar, in landscape in the left rail and screen headers.
- No dialogs or overlay panels: everything opens as a full screen with Back (in landscape the party
  picker docks beside the board or the labyrinth's floors, and the chosen adventurer beside the roster list). Gear changes in
  place on the Adventurer screen: tapping a slot or a stash item swaps the stash strip (in landscape
  the left column) for that slot's tray; nothing slides over the screen. The one exception: an action that spends (restore, upgrade, extend, rank up), lets an
  adventurer go (dismiss, swap) or gives up an item (sell, sell all, sell materials) or buys (the Market) confirms in a small centred
  card showing only its cost and time, what leaves, or the gold it brings, with Cancel and the action. Any scroll scrolls by dragging anywhere on it, and a control fires
  only on a tap that stayed within about 10 dp; a press that turns into a drag never fires. A card
  with only one action does it from a tap anywhere on it; a candidate's or the walk-in's card opens
  their sheet instead, and only its buttons act.
- A list of slots shows what can be acted on first, and at most one line for the soonest refill.
- A button shows only when its action applies (Train, Promote once earned, Rank up once its requirements are met).

## Roster

- Adventurers quest in parties of 1–4; an adventurer is in at most one party, and anyone in none
  is a reserve. Reserves can't go on quests; they can train, change gear, be promoted and
  be dismissed. New hires and walk-ins join the reserves. A party whose last member leaves is gone.
- Moving someone between parties or the reserves needs them and everyone in both parties home.
- A party's name is drawn as "The <Adjective> <Noun>" from a saved seed; the player can
  type over it (blank keeps the old name, at most 24 characters).
- A party's rank is its members' ranks averaged, rounded down (F=0 … S=6).
- Promotion is earned and free: rank E after 5 successful rank-E quests at level 3 or higher, rank
  D after 5 successful rank-D quests at level 6 or higher, rank C after 5 rank-C quests at level 10; the player presses Promote (or Promote all on the Desk), never
  automatic, and not while out. Each member counts the quests they succeeded on by rank (averaged
  absences count their expected successes, rounded down). A promotion raises the adventurer's two
  highest stats by 1, shown like a level-up. The Adventurer screen shows progress towards the
  next promotion.
- A save from before parties groups its adventurers into parties of up to 4 in roster order.
- The roster never holds more adventurers than the guild has beds. A hire is refused with nothing
  changed when gold is short or every bed is taken.
- Walk-ins arrive one at a time, the first a hidden 3–7 minutes into a game and each later one a
  hidden 20–28 hours after the one before (12–16 hours once the guild has reached rank E), from saved timestamps and seeds only; each waits until
  the next arrives. Accepting is free and needs a bed; with every bed taken, a
  walk-in can be swapped for a current adventurer. Dismissing returns gear to the stash where it
  fits; nobody out or training, and never the last adventurer, can go.
- Candidates are rank F until the guild reaches rank E; from that moment 70% are rank E (180
  gold, level 3). The Common room adds candidate slots only: 1, 2, then 2 by tier.
- Candidate slots refill from saved timestamps only, like the quest board: being away gives the same
  candidates as watching.
- A finished Tavern earns 10, 30, then 75 gold an hour by tier, from when each tier was reached,
  with no cap, paid into gold held at every check from saved timestamps only (one check after an
  absence pays what checking every second would). Training fills from saved timestamps only, up to
  its cap: a Training room gives up to 20, 40, then 40 XP a stint, with two trainees at
  tier 3. Gold held changes only by
  rewards (paid when the party is back, a floor's clear bonus included), goal claims, spending, Tavern pay and selling.
  Gold earned is everything but selling, counted for good from when each rank was reached.

## Hall

- The guild has a rank, F to S. A new game is rank F: one floor (Reception in order, a side room
  and a backroom damaged), Bram and Tobin, and what the Reception gives (4 beds, 1 candidate slot,
  2 board slots, a stash of 6). Extend above the guild's rank is refused; every room type can be built at any rank. Saves from
  before ranks keep their rooms, roster, stash and capacities.
- Hall rooms show their name, their fill, faint furniture and one icon for what can be done; no
  status text and no adventurer faces. Unbuilt parts of the building are not drawn.
- Each room type is built at most once, except a second Bunk room from rank D; more of one comes
  from upgrading it. Every room upgrades twice, by the builder, each type at its own price: tier 2
  needs rank E and tier 3 rank D, except the Bunk room (any rank: 2, 4, then 8 beds). A room's
  upgrade icon shows only when the rank allows its next tier. A tier counts from when its upgrade
  finished. Old saves keep any copies they have.
- Reputation changes only when a party comes home: +1, +2 or +3 for a success at rank F, E or D,
  −1 for a failure, never below 0; a story quest may set its own (The sealed gate: +3). Ranking up
  doesn't spend it.
- The guild ranks up at the Reception when the player presses Rank up, never automatically. F → E
  needs 15 reputation, every room that can take a job in use, 2 parties, The sealed gate done, and
  150 gold. E → D needs 60 reputation, 3 parties of 3 or more, hall level 10 (every room's tier
  added up), 400 gold earned since rank E, labyrinth floors 1–3 explored 60% on average with The
  Galleries cleared, The cook's debt and The lost survey done, and 500 gold. D → C needs 150
  reputation, The Third Ring cleared and 1,000 gold; rank C opens elite expeditions. Rank E adds the
  Entrance hall and three damaged rooms (north-east, east, front). Ranking up brings the board, candidates and walk-ins up to date first; rules that
  change with rank count from the moment it was reached. The Reception shows its icon only when
  ranking up is allowed.
- A Kitchen raises a returning party's quest XP total by 10, 20, then 30% by its tier at the
  return, rounded down, before it is shared.
- By tier an Infirmary heals 2×, 3×, then 4× as fast with injuries of 5, 3, then 2 s (10 s and
  1× without one); a Map room shows unknown challenges 10 s, 5 s, then at once after a quest reaches
  the board; a tier-3 Quest hall or Common room makes its slots refill twice as fast. Each counts
  from the moment its tier was reached.
- A Storeroom adds 6, 12, then 20 to the stash by tier, a Quest hall 1, 2, then 2 board slots;
  each extra slot exists from the moment its tier was reached. Extending to the upper floor needs rank D.
- The Armory opens from a button in the Hall header (from a new game) and by tapping a finished
  Storeroom; Back returns there. It holds the stash's fill and Sell all, the stash with Sell, Outfit,
  and once a Storeroom is finished its tier, Upgrade (exactly when the room's upgrade icon shows),
  what was sold since it was last opened, and the rules for arriving loot: Standard, Fine and
  Legendary each Keep | Sell, Keep upgrades on/off, and Copies to keep 1–9 (an arriving item sells
  when the stash already holds that many of it, upgrades included). An item is an upgrade when its
  bonuses add up to more than what at least one adventurer wears in its slot, an empty slot counting
  0. Defaults: Keep all three, Keep upgrades on, Copies 2. Without a finished Storeroom the rules
  don't apply. Rules change without a confirm card and are saved.

## Goals

- The Hall shows one goal strip: the first goal shown (story goals first), with Claim and a gold
  edge while any goal is done. A tap opens the Ledger, a full screen with Back listing every shown
  goal with Claim on done ones. A goal opens when the goals before it are claimed and is
  done when its count is met; its progress is computed from saved state, so time away can finish a
  goal but only the player claims it; a done goal also shows as a Claim row on the Desk. Claiming pays its reward and unlocks what it names, once.
- The story chain is the guided start. Side goals run beside it and never block it.
- A goal's unlock can open a story quest, the labyrinth or a room type (the Kitchen, after The cook's
  debt); a save that claimed a goal before it unlocked anything still gets the unlock.
- Auto unlocks with the side goal "Send 10 quests by hand": quests the player sends, counted when
  they come home. Until then no party can be on Quests and the order control offers no Quests. Saves from before
  goals keep Auto.

## Labyrinth

- The labyrinth opens when the goal "Finish The sealed gate" is claimed. Floor 1 is open from then;
  each floor after opens once the floor above is 50% explored.
- An expedition sends a whole party to an open floor, one party per floor at a time. A floor is
  never on the board, never expires, only a party on Explore takes it by itself, and it can be
  explored again after it is cleared. Its chance, damage, XP, gold, loot and reputation work as for a quest.
- A party home from a floor explores 20% of it and brings 3 of its material on a success, 5% and 1
  on a failure, up to 100%. The first time a floor reaches 100% it pays its clear bonus, once.
- A party on Explore is ready on Auto's rule; it then takes, of the open floors its rank allows,
  the deepest below 100% with no party on it, else the deepest with no party on it, else waits and
  tries again whenever it is ready again or a floor frees or opens. Its send's seed comes from
  saved state (party, floor, send time); everything a return brings applies as for a send by hand.
- Materials are counted apart from the stash and never fill it.
- Elite expeditions open from guild rank C: one every 720 s (stand-in) on a floor drawn from saved
  state, for 240 s, unless a party is sent; marked Deadly. They pay more, bring 3 of the floor's
  material on a success and never explore. On a failure, every member it brings to 0 health dies:
  gone for good, worn gear back to the stash where it fits, named in Needs you until seen. Nothing
  else ever kills: every other quest leaves at least 1 health.
- Each party on Quests shows an Elite switch, off by default: with it on, Auto may take an open elite
  by its usual rule. The averaged part of a long absence never takes one.

## Town

- The player never builds the town; places open as the guild grows. Once "Rank up to E" is
  claimed, a Market button in the Hall's header opens the Market as a full screen with Back. Until
  a second town place exists there is no Town view.
- The Market sells 4 gear items a "day" (2880 s stand-in), Standard or Fine, at 4 times their sell
  price; the stock is drawn from saved state and the day alone, so away equals watching, and a
  bought item stays sold until the next day. It buys labyrinth materials (Glowmoss 4, Riverglass
  6, Bone silver 10 each), all of one at a time. Buying is spending and selling is not gold earned.

## Quests

- Each party's order control (Rest | Quests | Explore) has segments at least 44 dp tall in the button
  font; in portrait it is a full-width line under the party, with Safe | Bold and Elite under it.
- Labyrinth quests are ordinary board quests shown with a Labyrinth tag.
- Story quests sit in a Story row above the board while open (a goal's unlock opens them). They
  don't expire or use a slot, their challenges are all known, and Auto never takes them. A failed
  one can be tried again; a success marks it done for good.
- Only a whole party goes out, never part of one or a mix; how many are out is limited only by
  ready parties. A party takes quests at most one rank above its own rank.
- Each party has an order, saved: Rest (the default), Quests (once Auto is unlocked, with Safe or
  Bold) or Explore (once the labyrinth is open and a Map room is finished). The party row shows the
  orders unlocked as a segmented control, hidden when none is; Safe|Bold and Elite show only under
  Quests. A save from before orders maps Auto on to Quests, keeping its mode and Elite, and Auto off
  to Rest. A party on Quests (Auto) is ready the
  moment every member is home, at full health, not injured and not training.
  It then takes the board quest its rank allows with the most gold among those whose shown chance's
  low end is at least 70% (Safe) or 40% (Bold); ties go to the higher low end, then board order;
  with none it waits and tries again whenever the board changes or it is ready again. Parties ready
  together pick in party order. An Auto send's seed comes from saved state (party, quest, send
  time). Turning Auto off lets the current quest finish; the party then stays home. Any party can
  still be sent by hand.
- Auto sends, returns, healing, refills and quests leaving all happen in time order from saved
  timestamps, so one check after an absence gives the same as checking every second.
- The board has a set number of slots (the Reception's and the Quest hall's). Sending a quest empties its slot, which refills after its
  own countdown with a quest not on the board and not out, whatever the outcome. A quest left on the
  board leaves after a time by its rank, and its slot refills the same way; each row shows its time
  left. Refills and leaving depend only on saved timestamps, so being away gives the same board as
  watching.
- The board offers only quests at most one rank above the guild's highest-ranked party, and
  only of the guild's rank or one either side, weighted toward the guild's own (R−1 10%, R 70%,
  R+1 20%). A player action that changes a rank brings the board up to date first.
- A party's chance of success and each member's health are fixed when it leaves; nothing done
  while it is out changes how the quest ends. Nobody heals while out.
- There is no debrief: everything a returning party brings (gold, XP, damage, injuries, healing,
  loot) applies at its return, once, and its members are free for new quests. Loot that finds the stash full never
  waits: of the stash and the new item, the lowest quality (Standard < Fine < Legendary) is sold
  at its Armory price, a tie selling the new item, and the guild counts the items sold so and their
  gold. Before that, an item the Storeroom's rules sell (its quality set to Sell and not kept
  as an upgrade, or the stash already holding Copies of it) is sold at once at its Armory price and counted the same way. Every level-up an adventurer's XP is enough for applies by itself whenever XP is added
  (returns, training, Auto, the averaged part, old saves at the next check); nobody presses
  Level up. Needs you, on the Desk, holds only decisions: a Claim row per done goal, "N can be
  promoted" with Promote all, Rank up ready, and each death not yet seen. Back from what a row opens
  returns to the Desk; the Desk tab counts the rows, and with none the Desk says nothing needs a
  decision.
- Any stash item sells from the Armory, by quality: Standard 3, Fine 15, Legendary 60 gold. Worn
  items don't sell. Sell all sells every stash item, Legendary included, shown only when the stash
  has an item; like Sell, it is not counted as items sold.
- A quest's XP is the party's total: each member gains the total ÷ party size, rounded down, but at least 1. A
  failed quest pays no gold and a quarter of the XP, at least 1.
- One class per stat: Strength Fighter, Agility Rogue, Perception Ranger, Mind Mage, Spirit Cleric,
  Defence Paladin, Endurance Barbarian, Presence Bard, Luck Gambler. An adventurer's class is their
  highest stat, gear included, a tie going to the stat shown first, so gear can make anyone any
  class. A challenge tests the party's weighted stats, gear included, and a quest's chance averages
  its challenges with the weakest counted twice.
- Growth is the adventurer's own; gear never changes it. Their Potential, the class of their
  highest growth, shows from the start on the Adventurer screen and the candidate and walk-in
  sheets. A candidate leans to one class: that stat 7±1 growing at 0.6, one other (never Luck) 5±1
  at 0.4, the rest 3±1 at 0.28.
- Spirit and Luck help the whole party: Spirit cuts everyone's damage; Luck brings more and better
  loot, softens a failure and may give a lucky break (the weakest challenge counts as just met),
  all fixed at send. What Luck does is never explained on screen, and a lucky break is never shown.
- Every recruit arrives wearing at least their Potential's own Standard weapon. Each starter's
  gear makes them the class of their Potential (Bram Fighter, Tobin Rogue, Ilse Mage, Maren Cleric).
- Every class has its own gear: a Standard item in each slot with its stat the largest bonus, Fine
  items in at least two slots and a Legendary in at least one. Standard items add 1–2 in all, Fine
  3, Legendary 6–7, in at most two stats.
- Gear has four slots: Weapon, Armour, Off-hand, Charm. Head, clothes and armour items go in
  Armour; belt, back and neck items in Charm. Every item keeps its stats and its look (it is drawn
  on the figure where it always was). A save from before four slots keeps, in each slot, the worn
  item with the highest bonus total, a tie going to the earlier old slot (head, clothes, armour,
  belt, weapon, off-hand, back, neck); the rest goes to the stash once, at the first check, where a
  full stash sells the worst and counts it. Candidates and the waiting walk-in keep the best for
  each slot and drop the rest.
- Each adventurer is outfitted toward one of the 9 classes, their Potential by default, and any slot can be pinned; both are saved. Outfit (Armory,
  shown only when it would change something): everyone who can change gear now, in roster order,
  each unpinned slot in slot order, wears the stash item with the highest score if it beats what
  they wear (empty scores 0, a tie to the earlier stash item), repeated until nothing changes; what
  is replaced goes to the stash for others. Score = 2 × the item's bonus in the class's stat + 1 ×
  its others. Nobody ends with a lower score in any slot. A full-screen preview lists who changes,
  their target, old → new per slot and the stat gains; applying it is the confirmation.
- Outfit on return comes with the Storeroom's tier 2 (shown once that upgrade has finished; until
  then the Armory says so; a save with it already on keeps it), off by default and saved: each party coming home
  is outfitted the same way at its return, in time order, and each Auto party at the end of the
  averaged part of a long absence, in party order.
- The picker shows the chance as a range: ±10 around what the known challenges give, an unknown
  challenge counted as an even match and a lucky break left out. Until every challenge is known the
  real chance may lie outside it.
- The guild learns its quests: every party back from a quest, whatever the outcome, adds 1 point to
  that quest's chance, up to +15. It counts in the chance shown and is fixed when a party leaves.
