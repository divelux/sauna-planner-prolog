# sauna_planner (SWI-Prolog pack)

Plan a sauna session in Prolog. Give it the kind of sauna, the temperature, the bather's experience and the time available. It works out how many rounds fit, how long each one is, how long to cool down, and how much water to drink.

Leave the kind of sauna, the experience or the unit unbound and it enumerates them, so you can also ask the question backwards.

Plain Prolog, no dependencies, no network. MIT license. Made by [DIVELUX](https://diveluxsaunahat.com/pages/sauna-tools), a small family brand in Irvine, California that makes handmade wool sauna hats.

## Install

```prolog
?- pack_install(sauna_planner).
?- use_module(library(sauna_planner)).
```

## Use

```prolog
?- sauna_plan([type(dry), temp(175), unit(f), level(regular), total(90)], P),
   print_sauna_plan(P).
Finnish, dry, 175 °F, regular bather, 65 of 90 min
    0 min  Round 1           11 min
   11 min  Break             11 min
   22 min  Round 2           11 min
   33 min  Break             11 min
   44 min  Round 3           11 min
   55 min  Final cool-down   10 min
  Water: 6 glasses (1 before, 2 between rounds, 3 after)
  Not medical advice. Step out if you feel dizzy, sick or faint.
```

Which saunas give a first-timer two rounds in 45 minutes?

```prolog
?- sauna_plan([type(T), level(new), total(45)], P), P.rounds >= 2.
```

What is the shortest visit that fits three rounds in a 70 °C banya?

```prolog
?- between(15, 180, M),
   sauna_plan([type(banya), temp(70), unit(c), level(regular), total(M)], P),
   P.rounds =:= 3, !.
```

How much cooler is the lower bench?

```prolog
?- sauna_ladder([type(banya)], Rungs).
```

## Predicates

| Predicate | What it does |
| --- | --- |
| `sauna_plan(+Options, -Plan)` | Plan a session. `Plan` is a dict |
| `print_sauna_plan(+Plan)` | Print a plan as a short schedule |
| `sauna_ladder(+Options, -Rungs)` | `rung(Place, Meters, C, F)` from ceiling to floor |
| `sauna_type(?Type, ?Label)` | `dry`, `loyly`, `banya`, `steam`, `infrared` |
| `sauna_level(?Level, ?Label)` | `new`, `regular`, `seasoned` |
| `sauna_range(?Type, ?Unit, ?Min, ?Max, ?Default)` | Usual thermometer range |
| `celsius_fahrenheit(?C, ?F)` | Convert in either direction |

Options: `type/1` (default `dry`), `level/1` (default `new`), `unit/1` (`f` or `c`, default `f`), `temp/1` and `total/1` (minutes, default 60). Numbers outside the usual range are clamped. An unknown type, level or unit is a `domain_error`.

Keys of the plan: `type`, `level`, `unit`, `temp`, `total`, `rounds`, `round_min`, `rest_min`, `cool_min`, `heat_min`, `used_min`, `spare_min`, `trimmed`, `bench`, `water` and `segments`.

## Where the numbers come from

These are conservative, commonly repeated sauna conventions for healthy adults: single stays of no more than 15 to 20 minutes in a hot room, shorter when it is hotter or steamier, a break at least as long as the round, and water before, between and after. They are not research findings and **not medical advice**. If you have a health condition, talk to your doctor first. The heat ladder is a straight-line illustration, not a measurement.

The numbers are the same as in [sauna-planner-core](https://github.com/divelux/sauna-planner-core) for JavaScript and [sauna-planner](https://github.com/divelux/sauna-planner-py) for Python. The tests compare 1,800 plans with the Python package.

```sh
swipl -g run_tests -t halt tests/test_sauna_planner.pl
```
