:- use_module(library(plunit)).
:- use_module('../tests/test_halley7').

:- initialization((run_tests, halt), main).
