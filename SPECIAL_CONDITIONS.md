# Special conditions

Project Paradise currently defines 12 status effects. A Fakemon normally has one primary condition at a time. Flinch and Infatuated are tracked separately and can coexist with a primary condition.

| Condition | Effect | Duration |
| --- | --- | --- |
| Asleep | Blocks moves unless they explicitly work during sleep, such as Sleep Talk. | 1–4 action attempts. Ordinary moves remain blocked on the recovery attempt. |
| Burned | Reduces Attack and Defense used in physical damage calculations by 25%. Deals 1/8 of maximum HP after the affected Fakemon moves. | Persists until cleared. |
| Condemned | Reduces Special Defense used in damage calculations by 20%. Using a Special attack triggers self-damage calculated with 30 base power. Clearing the condition exposes the Fakemon to double Light damage until it leaves the field. | Persists until cleared. |
| Confusion | Makes the affected Fakemon act unpredictably. The player’s move-selection flow picks a random usable move. | 2–5 action attempts, or until cleared. |
| Despairing | Each attempted move has a 20% chance to fail. Clearing the condition exposes the Fakemon to double Dark damage until it leaves the field. | Persists until cleared. |
| Flinch | Prevents the affected Fakemon from acting if its action is still pending that turn. | Consumed on the blocked action or cleared at turn end. |
| Frozen | Blocks moves while frozen. | 1–4 action attempts, including the recovery attempt. |
| Infatuated | Stacks up to five times. Each stack adds a 10 percentage point chance to ignore a command if the source is of the opposite gender. Genderless Fakemon instead lose 10% of their effective attack strength per stack. In Fey Gardens, each source’s first application adds an extra stack. | Battle-only and removable. |
| Paralyzed | Each attempted move has a 15% chance to fail. Blocks fleeing and voluntary switching for the affected player battler. | Persists until cleared. |
| Poisoned | Deals 1/16 of maximum HP at the end of each battle turn and 1 HP per overworld step. | Persists until cleared. |
| Rusting | Deals the same damage as Poisoned. Monsoon can apply it to active Steel Fakemon, including those entering the field during the weather. | Persists until cleared, including after Monsoon ends. |
| Slowed | Reduces effective Speed by 25%. | Persists until cleared. |

The battle engine rounds fractional status damage down and applies a minimum of 1 HP to burn, poison, and rust ticks. Moves that cure conditions and medical wards can clear applicable effects.

The condition registry lives in `data/battle_data.json`. Battle and overworld behavior are implemented in `battle/battle.gd` and `world/main.gd`.
