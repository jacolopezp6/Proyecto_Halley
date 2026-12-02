:- begin_tests(halley7).

:- use_module('../../src/prolog/halley7').
:- use_module('../../src/prolog/demo_case').
:- use_module('../../src/prolog/event_adapter').
:- dynamic test_fixture_path/1.
:- prolog_load_context(directory, TestDirectory),
   directory_file_path(TestDirectory, 'fixtures/case_contract_demo.json', FixturePath),
   assertz(test_fixture_path(FixturePath)).

fixture(KB) :- demo_kb(KB).

test(normalize_lab_b_underscore) :-
    normalize_module('LAB_B', Canonical), assertion(Canonical == 'lab-b').

test(normalize_lab_b_hyphen) :-
    normalize_module('LAB-B', Canonical), assertion(Canonical == 'lab-b').


test(json_adapter_accepts_valid_exact_events_and_skips_ambiguous) :-
    test_fixture_path(FixturePath),
    load_case_json(FixturePath, case(_CaseId, KB)),
    assertion(member(person_observation('demo-observation-01', 'researcher-demo-01', 'lab-a', 1200), KB)),
    assertion(member(presence_count('demo-presence-01', 'lab-a', 1250, 3), KB)),
    assertion(member(card_access('demo-access-01', 'card-demo-01', 1250, 'P2', 'lab-a', enter, granted), KB)),
    assertion(\+ member(person_observation('demo-clock-ambiguous', _, _, _), KB)).

test(person_found_only_with_individual_evidence) :-
    fixture(KB),
    who_could_be_in_module(KB, 'LAB-A', 1100, 1300,
        answer(possible, _, Evidence, _)),
    assertion(memberchk('demo-observation-01', Evidence)).

test(aggregate_presence_does_not_identify_person) :-
    KB = [module('lab-a'), presence_count('pres-01', 'lab-a', 1200, 4)],
    who_could_be_in_module(KB, 'lab-a', 1100, 1300,
        answer(unknown, _, [], Assumptions)),
    assertion(memberchk(presence_count_is_aggregate, Assumptions)).

test(route_exactly_six_minutes) :-
    fixture(KB),
    route_feasible(KB, com, 'lab-b', 6, possible,
        answer(possible, _, Evidence, _)),
    assertion(Evidence \= []).

test(route_too_fast_is_impossible_when_topology_complete) :-
    fixture(KB),
    route_feasible(KB, com, 'lab-b', 5, impossible,
        answer(impossible, _, _, _)).

test(cyclic_graph_terminates) :-
    fixture(KB),
    shortest_route(KB, com, com, 0, [com], []).

test(disconnected_in_complete_topology_is_impossible) :-
    KB = [topology_complete(true), module(a), module(b)],
    route_feasible(KB, a, b, 10, impossible, answer(impossible, _, _, _)).

test(disconnected_in_incomplete_topology_is_unknown) :-
    KB = [topology_complete(false), module(a), module(b)],
    route_feasible(KB, a, b, 10, unknown, answer(unknown, _, _, _)).

test(card_permission_possible) :-
    fixture(KB),
    card_use_assessment(KB, 'researcher-demo-01', 'card-demo-01', 'LAB_A', 1200,
        answer(possible, _, Evidence, _)),
    assertion(memberchk('demo-holder-01', Evidence)),
    assertion(memberchk('demo-permission-01', Evidence)).

test(explicit_card_denial_is_impossible) :-
    fixture(KB),
    card_use_assessment(KB, 'researcher-demo-02', 'card-demo-02', 'LAB-B', 1200,
        answer(impossible, _, ['demo-denial-01'], _)).

test(card_without_permission_is_unknown) :-
    fixture(KB),
    card_use_assessment(KB, 'researcher-demo-01', 'card-demo-01', 'LAB-B', 1200,
        answer(unknown, _, _, _)).

test(p8_emergency_lever_opens_without_card) :-
    fixture(KB),
    door_access_assessment(KB, p8, 1550,
        answer(possible, _, Evidence, Assumptions)),
    assertion(memberchk('demo-lever-p8', Evidence)),
    assertion(memberchk(actor_not_identified, Assumptions)).

test(internal_doors_unlock_during_blackout) :-
    fixture(KB),
    door_access_assessment(KB, p1, 1550,
        answer(possible, _, Evidence, Assumptions)),
    assertion(memberchk('demo-power-cut-01', Evidence)),
    assertion(memberchk(actor_not_identified, Assumptions)).

test(no_reader_means_no_card_trace) :-
    fixture(KB),
    door_access_assessment(KB, p6, 1200,
        answer(unknown, _, _, Assumptions)),
    assertion(memberchk(no_reader_no_card_trace, Assumptions)).

test(conflicting_observations_do_not_force_answer) :-
    KB = [exclusive_location(true),
          person_observation(e1, person_a, lab_a, 100),
          person_observation(e2, person_a, lab_b, 100)],
    person_at(KB, person_a, lab_a, 100, 0,
        answer(unknown, _, [e1,e2], [conflicting_individual_observations])).

test(explicit_contradiction_is_impossible_under_exclusivity) :-
    KB = [exclusive_location(true),
          person_observation(e2, person_a, lab_b, 100)],
    person_at(KB, person_a, lab_a, 100, 0,
        answer(impossible, _, [e2], [])).

test(no_data_is_unknown_not_false) :-
    person_at([], person_a, lab_a, 100, 0, answer(unknown, _, [], _)).

test(where_person_with_multiple_locations_is_unknown) :-
    KB = [person_observation(e1, p, lab_a, 100),
          person_observation(e2, p, lab_b, 100)],
    where_person(KB, p, 100, 0, answer(unknown, _, [e1,e2], [conflicting_locations])).

:- end_tests(halley7).
