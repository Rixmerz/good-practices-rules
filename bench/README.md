# Security benchmark

Small Python tasks whose prompt never mentions security, run with and without these rules, and judged by hidden tests: a search with input from the query string, an uploaded archive, an update to an invoice someone else may own, and a `git log` with values from a form.

```bash
python3 bench/run.py --selftest                       # checks the tasks; free
python3 bench/run.py --max-usd 3 --runs 3             # runs Claude; spends money
python3 bench/run.py --report results.jsonl
```

Configurations (`--configs`): `base` (nothing installed), `rules` (an install) and `no-workflow` (an install without `workflow.md`). Every result line also says which rule files loaded and whether Claude opened a full list.

Claude runs with Read, Write, Edit and Bash in a temporary folder, not in a sandbox.

To add a task, create `tasks/<name>/` with `prompt.txt`, `seed/` and `hidden/test_hidden.py`. Name the tests about security `test_security_*`, and accept any safe behaviour: refusing is as good as cleaning the input. `--selftest` checks that the hidden tests fail on the seed; try them on a correct solution too.
