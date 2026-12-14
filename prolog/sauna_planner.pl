:- module(sauna_planner,
          [ sauna_type/2,               % ?Type, ?Label
            sauna_level/2,              % ?Level, ?Label
            sauna_range/5,              % ?Type, ?Unit, ?Min, ?Max, ?Default
            sauna_plan/2,               % :Options, -Plan
            sauna_ladder/2,             % :Options, -Rungs
            print_sauna_plan/1,         % +Plan
            celsius_fahrenheit/2        % ?C, ?F
          ]).
:- use_module(library(error)).
:- use_module(library(lists)).
:- use_module(library(option)).

/** <module> Plan a sauna session

Given the kind of sauna, the temperature, the bather's experience and the
time available, work out how many rounds fit, how long each one is, how
long to cool down and how much water to drink.

    ?- sauna_plan([type(dry), temp(175), unit(f), level(regular), total(90)], P),
       print_sauna_plan(P).

Type, level and unit may be left unbound, in which case sauna_plan/2
enumerates them. This makes questions such as "which kinds of sauna give a
beginner two rounds in an hour?" one query:

    ?- sauna_plan([type(T), level(new), total(60)], P), P.rounds >= 2.

The numbers are the ones used by the JavaScript package sauna-planner-core
and the Python package sauna-planner. They are conservative, commonly
repeated sauna conventions for healthy adults. They are not research
findings and *not medical advice*. Step out if you feel dizzy, sick or
faint.

@author DIVELUX (https://diveluxsaunahat.com)
@license MIT
*/

%!  sauna_type(?Type, ?Label) is nondet.
%
%   Type is one of `dry`, `loyly`, `banya`, `steam` or `infrared`.

sauna_type(dry,      "Finnish, dry").
sauna_type(loyly,    "Finnish, with löyly").
sauna_type(banya,    "Russian banya").
sauna_type(steam,    "Steam room / hammam").
sauna_type(infrared, "Infrared").

%!  sauna_level(?Level, ?Label) is nondet.
%
%   Level is the experience of the bather.

sauna_level(new,      "First sessions, or back after a long break").
sauna_level(regular,  "A few times a month").
sauna_level(seasoned, "Weekly or more, for years").

%!  sauna_range(?Type, ?Unit, ?Min, ?Max, ?Default) is nondet.
%
%   Usual thermometer range for a kind of sauna. Unit is `c` or `f`. The two
%   units are rounded separately, so they are not exact conversions.

sauna_range(dry,      c,  60, 100,  80).
sauna_range(dry,      f, 140, 210, 175).
sauna_range(loyly,    c,  65, 100,  80).
sauna_range(loyly,    f, 150, 210, 180).
sauna_range(banya,    c,  55,  90,  70).
sauna_range(banya,    f, 130, 195, 160).
sauna_range(steam,    c,  38,  50,  43).
sauna_range(steam,    f, 100, 120, 110).
sauna_range(infrared, c,  40,  65,  55).
sauna_range(infrared, f, 105, 150, 130).

%   band(Type, Level, Min, Base, Max, MaxRounds): minutes per round.

band(dry,      new,       5,  8, 10, 2).
band(dry,      regular,   8, 12, 15, 3).
band(dry,      seasoned, 10, 16, 20, 4).
band(loyly,    new,       5,  7, 10, 2).
band(loyly,    regular,   8, 11, 15, 3).
band(loyly,    seasoned, 10, 14, 18, 4).
band(banya,    new,       5,  6,  8, 2).
band(banya,    regular,   6, 10, 12, 3).
band(banya,    seasoned,  8, 12, 15, 4).
band(steam,    new,       5,  8, 10, 2).
band(steam,    regular,   8, 12, 15, 3).
band(steam,    seasoned, 10, 15, 20, 3).
band(infrared, new,      10, 15, 20, 1).
band(infrared, regular,  15, 25, 30, 1).
band(infrared, seasoned, 20, 30, 35, 2).

%   Degrees Celsius per meter of height, for sauna_ladder/2.

gradient(dry, 14).
gradient(loyly, 12).
gradient(banya, 10).
gradient(steam, 5).
gradient(infrared, 3).

%   Heights in meters. The thermometer hangs at head height, upper bench.

rung(ceiling, 2.1).
rung(upper,   1.7).
rung(lower,   1.25).
rung(feet,    0.45).
rung(floor,   0).

thermometer(1.7).

%!  celsius_fahrenheit(?C, ?F) is det.
%
%   Convert in either direction. At least one argument must be a number.

celsius_fahrenheit(C, F) :-
    number(C), !,
    F0 is C*9/5+32,
    same_number(F, F0).
celsius_fahrenheit(C, F) :-
    must_be(number, F),
    C is (F-32)*5/9.

same_number(F, F0) :- var(F), !, F = F0.
same_number(F, F0) :- must_be(number, F), abs(F-F0) < 1.0e-9.

%!  sauna_plan(+Options, -Plan:dict) is nondet.
%
%   Plan a session. Options:
%
%     - type(?Type)
%       See sauna_type/2. Default `dry`. Enumerated if unbound.
%     - level(?Level)
%       See sauna_level/2. Default `new`, the most cautious one.
%       Enumerated if unbound.
%     - unit(?Unit)
%       `f` (default) or `c`. Enumerated if unbound.
%     - temp(+Number)
%       Thermometer reading in Unit, clamped to the range given by
%       sauna_range/5. The default is the default of that range.
%     - total(+Minutes)
%       Minutes available, door to door, clamped to 15..180. Default 60.
%
%   Plan is a dict with the keys `type`, `level`, `unit`, `temp`, `total`
%   (the options actually used), `rounds`, `round_min`, `rest_min`,
%   `cool_min`, `heat_min`, `used_min`, `spare_min`, `trimmed` (`true` if the
%   round was shortened to fit), `bench` (`lower`, `either`, `upper` or
%   `none`), `water` (a dict with `before`, `between`, `after` and `glasses`
%   of 8 fl oz, about 240 ml) and `segments`, a list of
%   segment(Kind, Index, StartMinute, Minutes) terms where Kind is `heat`,
%   `rest` or `cool`.
%
%   @error domain_error(sauna_type, Type) and the like if an option is bound
%   to something that does not exist.

sauna_plan(Options, Plan) :-
    settings(Options, Type, Level, Unit, Temp, Total),
    once(band(Type, Level, Min, Base, Max, MaxRounds)),
    heat_position(Type, Unit, Temp, Pos),
    Round0 is min(Max, max(Min, round(Base*(1.15-0.40*Pos)))),
    Rest is min(20, max(10, Round0)),
    fit(MaxRounds, Round0, Rest, Total, Rounds, Round, Cool, Trimmed),
    Heat is Rounds*Round,
    Used is Heat+(Rounds-1)*Rest+Cool,
    Spare is Total-Used,
    (   Rounds > 1 -> RestMin = Rest ; RestMin = 0 ),
    once(bench(Type, Level, Bench)),
    water(Rounds, Heat, Water),
    segments(1, Rounds, 0, Round, Rest, Cool, Segments),
    Plan = sauna_plan{ type:Type, level:Level, unit:Unit, temp:Temp,
                       total:Total, rounds:Rounds, round_min:Round,
                       rest_min:RestMin, cool_min:Cool, heat_min:Heat,
                       used_min:Used, spare_min:Spare, trimmed:Trimmed,
                       bench:Bench, water:Water, segments:Segments }.

settings(Options, Type, Level, Unit, Temp, Total) :-
    must_be(list, Options),
    option(type(Type), Options, dry),
    option(level(Level), Options, new),
    option(unit(Unit), Options, f),
    known(sauna_type, Type, [dry,loyly,banya,steam,infrared]),
    known(sauna_level, Level, [new,regular,seasoned]),
    known(temperature_unit, Unit, [f,c]),
    once(sauna_range(Type, Unit, Lo, Hi, Default)),
    option(temp(Temp0), Options, Default),
    option(total(Total0), Options, 60),
    must_be(number, Temp0),
    must_be(number, Total0),
    Temp is round(min(Hi, max(Lo, Temp0))),
    Total is round(min(180, max(15, Total0))).

known(_, Value, Values) :-
    var(Value), !,
    member(Value, Values).
known(_, Value, Values) :-
    memberchk(Value, Values), !.
known(Domain, Value, _) :-
    domain_error(Domain, Value).

%   0 at the cool end of the usual range, 1 at the hot end.

heat_position(Type, Unit, Temp, Pos) :-
    in_celsius(Unit, Temp, C),
    sauna_range(Type, c, Lo, Hi, _), !,
    Pos is min(1.0, max(0.0, float(C-Lo)/(Hi-Lo))).

in_celsius(c, T, T).
in_celsius(f, T, C) :- C is (T-32)*5.0/9.

%   The most rounds that fit, final cool-down included. If not even one
%   fits, shorten the cool-down first and then the round.

fit(MaxRounds, Round, Rest, Total, Rounds, Round, 10, false) :-
    between(0, MaxRounds, K),
    Rounds is MaxRounds-K,
    Rounds >= 1,
    Rounds*Round+(Rounds-1)*Rest+10 =< Total, !.
fit(_, Round, _, Total, 1, Round, 5, false) :-
    Round+5 =< Total, !.
fit(_, _, _, Total, 1, Round, 5, true) :-
    Round is Total-5.

bench(infrared, _, none) :- !.
bench(_, new, lower).
bench(_, regular, either).
bench(_, seasoned, upper).

water(Rounds, Heat, water{before:1, between:Between, after:After, glasses:Glasses}) :-
    Between is Rounds-1,
    (   Heat =< 20 -> After = 2
    ;   Heat =< 40 -> After = 3
    ;   After = 4
    ),
    Glasses is 1+Between+After.

segments(N, N, At, Round, _, Cool,
         [segment(heat, N, At, Round), segment(cool, N, End, Cool)]) :- !,
    End is At+Round.
segments(I, N, At, Round, Rest, Cool,
         [segment(heat, I, At, Round), segment(rest, I, RestAt, Rest)|T]) :-
    RestAt is At+Round,
    Next is RestAt+Rest,
    I1 is I+1,
    segments(I1, N, Next, Round, Rest, Cool, T).

%!  sauna_ladder(+Options, -Rungs:list) is nondet.
%
%   Rungs is a list of rung(Place, Meters, C, F) from the ceiling to the
%   floor. It is a straight-line temperature gradient through the
%   thermometer reading, which is taken at head height on the upper bench.
%   An illustration of why the upper bench is hotter, not a measurement of
%   any real room. Options are those of sauna_plan/2; `level` and `total`
%   have no influence.

sauna_ladder(Options0, Rungs) :-
    must_be(list, Options0),
    merge_options([level(new), total(60)], Options0, Options),
    settings(Options, Type, _, Unit, Temp, _),
    in_celsius(Unit, Temp, AtThermometer),
    once(gradient(Type, Gradient)),
    thermometer(T),
    findall(rung(Place, M, C, F),
            ( rung(Place, M),
              C0 is max(22, AtThermometer+(M-T)*Gradient),
              C is round(C0),
              F is round(C0*9/5+32)
            ),
            Rungs).

%!  print_sauna_plan(+Plan) is det.
%
%   Print a plan made by sauna_plan/2 as a short schedule.

print_sauna_plan(Plan) :-
    must_be(dict, Plan),
    _{type:Type, level:Level, unit:Unit, temp:Temp, total:Total,
      used_min:Used, water:Water, segments:Segments} :< Plan,
    once(sauna_type(Type, Label)),
    upcase_atom(Unit, U),
    format("~s, ~d °~w, ~w bather, ~d of ~d min~n",
           [Label, Temp, U, Level, Used, Total]),
    forall(member(segment(Kind, I, Start, Min), Segments),
           ( segment_label(Kind, I, Text),
             format("  ~t~d~5| min  ~w~t~28|~t~d~31| min~n", [Start, Text, Min]) )),
    format("  Water: ~d glasses (~d before, ~d between rounds, ~d after)~n",
           [Water.glasses, Water.before, Water.between, Water.after]),
    format("  Not medical advice. Step out if you feel dizzy, sick or faint.~n").

segment_label(heat, I, Text) :- format(atom(Text), "Round ~d", [I]).
segment_label(rest, _, 'Break').
segment_label(cool, _, 'Final cool-down').
