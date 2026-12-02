:- module(demo_case, [demo_kb/1]).

% TODOS los hechos de este archivo son ficticios y sirven solo para probar el motor.
demo_kb([
    topology_complete(true),
    exclusive_location(true),
    card_exclusive(true),
    module(com), module(dor), module('lab-a'), module('lab-b'), module(gen), module(rad), module(alm), module(ext),
    passage(com, dor, 2, 'demo-passage-01'),
    passage(dor, 'lab-a', 2, 'demo-passage-02'),
    passage('lab-a', 'lab-b', 2, 'demo-passage-03'),
    passage('lab-b', gen, 2, 'demo-passage-04'),
    passage(gen, rad, 2, 'demo-passage-05'),
    passage(rad, com, 2, 'demo-passage-06'),
    passage(gen, alm, 2, 'demo-passage-07'),
    passage(alm, ext, 2, 'demo-passage-08'),
    door(p1, normal, no_reader, true, 'demo-door-p1'),
    door(p6, normal, no_reader, true, 'demo-door-p6'),
    door(p8, emergency, reader, true, 'demo-door-p8'),
    emergency_lever(p8, 'demo-lever-p8'),
    card_holder('card-demo-01', 'researcher-demo-01', 'demo-holder-01'),
    card_permission('card-demo-01', 'lab-a', 1000, 2000, 'demo-permission-01'),
    card_denied('card-demo-02', 'researcher-demo-02', 'lab-b', 1000, 2000, 'demo-denial-01'),
    power_cut(1500, 1600, 'demo-power-cut-01'),
    person_observation('demo-observation-01', 'researcher-demo-01', 'lab-a', 1200),
    card_access('demo-access-01', 'card-demo-01', 1250, p2, 'lab-a', enter, granted),
    presence_count('demo-presence-01', 'lab-a', 1250, 3)
]).
