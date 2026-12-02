:- use_module(library(plunit)).
:- prolog_load_context(directory, SourceDirectory),
   directory_file_path(SourceDirectory, '../../tests/prolog/test_halley7.pl', TestFile),
   absolute_file_name(TestFile, AbsoluteTestFile),
   consult(AbsoluteTestFile).

:- initialization((run_tests, halt), main).
