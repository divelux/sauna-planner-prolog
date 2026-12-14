:- use_module(library(plunit)).
%   Use the module next to this file, installed as a pack or not.
:- use_module('../prolog/sauna_planner').
:- use_module(library(aggregate)).
:- use_module(library(lists)).
:- discontiguous v/14, l/4.
:- include(vectors).

:- begin_tests(sauna_planner).

test(vectors_loaded, N-M == 1800-417) :-
    aggregate_all(count, user:v(_,_,_,_,_,_,_,_,_,_,_,_,_,_), N),
    aggregate_all(count, user:l(_,_,_,_), M).
test(plans_match_reference, Wrong == []) :-
    findall(v(T,L,U,Te,To),
            ( user:v(T,L,U,Te,To,Ro,R,Re,C,Us,Tr,B,G,S),
              \+ same_plan(T,L,U,Te,To, [Ro,R,Re,C,Us,Tr,B,G,S]) ),
            Wrong).
test(ladders_match_reference, Wrong == []) :-
    findall(l(T,U,Te),
            ( user:l(T,U,Te,Rs), \+ same_ladder(T,U,Te,Rs) ),
            Wrong).
test(defaults) :-
    sauna_plan([], P),
    _{type:dry, level:new, unit:f, temp:175, total:60} :< P.
test(enumerates, N == 30) :-
    aggregate_all(count, sauna_plan([type(_),level(_),unit(_)], _), N).
test(binds_options, all(T == [infrared])) :-
    sauna_plan([type(T), level(new), total(60)], P), P.rounds =:= 1.
test(never_runs_over) :- never_over.
test(bad_type, error(domain_error(sauna_type, swimming))) :-
    sauna_plan([type(swimming)], _).
test(bad_temp, error(type_error(number, hot))) :-
    sauna_plan([temp(hot)], _).
test(c_to_f, F =:= 176) :- celsius_fahrenheit(80, F).
test(f_to_c, C =:= 80) :- celsius_fahrenheit(C, 176).
test(both) :- celsius_fahrenheit(100, 212).
test(both_wrong, fail) :- celsius_fahrenheit(100, 211).
test(prints) :-
    sauna_plan([level(regular), total(90)], P),
    with_output_to(string(S), print_sauna_plan(P)),
    once(sub_string(S, _, _, _, "Round 3")).

same_plan(T, L, U, Te, To, Expected) :-
    findall(P, sauna_plan([type(T),level(L),unit(U),temp(Te),total(To)], P), [Plan]),
    Expected == [Plan.rounds, Plan.round_min, Plan.rest_min, Plan.cool_min,
                 Plan.used_min, Plan.trimmed, Plan.bench, Plan.water.glasses,
                 Plan.segments].

same_ladder(T, U, Te, Expected) :-
    sauna_ladder([type(T),unit(U),temp(Te)], Rungs),
    findall(r(K,C,F), member(rung(K,_,C,F), Rungs), Got),
    Got == Expected.

never_over :-
    forall(( between(15, 180, M), sauna_plan([type(_),level(_),total(M)], P) ),
           fits(P, M)).

fits(P, M) :- P.used_min =< M, P.spare_min =:= M-P.used_min.

:- end_tests(sauna_planner).
