:- use_module(halley7).
:- use_module(demo_case).

main :-
    demo_kb(KB),
    writeln('=== HALLEY-7 | DEMOSTRACION SINTETICA C2 ==='),
    who_could_be_in_module(KB, 'LAB_A', 1100, 1300, InModule),
    writeln('1) Personas compatibles con LAB-A:'), portray_clause(InModule),
    route_feasible(KB, com, 'lab-b', 6, RouteStatus, RouteAnswer),
    format('2) Ruta COM -> LAB-B en 6 minutos: ~w~n', [RouteStatus]), portray_clause(RouteAnswer),
    route_feasible(KB, com, 'lab-b', 5, TooFastStatus, TooFastAnswer),
    format('3) Ruta COM -> LAB-B en 5 minutos: ~w~n', [TooFastStatus]), portray_clause(TooFastAnswer),
    door_access_assessment(KB, p8, 1550, P8),
    writeln('4) Puerta P8 durante demostracion:'), portray_clause(P8),
    where_person(KB, 'researcher-demo-99', 1250, 0, Unknown),
    writeln('5) Persona sin observaciones:'), portray_clause(Unknown),
    writeln('NOTA: los identificadores demo-* son ficticios y no son evidencia del caso real.').

:- initialization(main, main).
