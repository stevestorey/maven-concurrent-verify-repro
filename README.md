# Maven 4 concurrent builder: goals bound to verify run before the phases verify contains

With `-b concurrent`, goals bound to `verify` run before compilation, tests and packaging. Quality
checks find nothing to check and pass, so the build reports BUILD SUCCESS although, for example, an
integration test failed. This happens with any number of threads, including `-T1`.

## Reproduce

```sh
git clone https://github.com/stevestorey/maven-concurrent-verify-repro.git
cd maven-concurrent-verify-repro
MVN=/path/to/maven-4/bin/mvn ./check.sh -b concurrent -T1C   # BROKEN
MVN=/path/to/maven-4/bin/mvn ./check.sh                      # OK (default builder)
MVN=/path/to/maven-3/bin/mvn ./check.sh                      # OK
```

`check.sh` runs `clean verify` once per plugin profile. None of the executions in the POM sets a
phase: `verify` is the default phase of each of these goals.

| Profile | Goal | What the goal should do |
| --- | --- | --- |
| `failsafe` | `failsafe:verify` 3.6.1 | fail the build, because `CalcIT` fails |
| `jacoco` | `jacoco:check` 0.8.16 | fail the build, because line coverage is below 90% |
| `analyze` | `dependency:analyze-only` 3.11.0 | fail the build, because `commons-lang3` is unused |
| `gpg` | `gpg:sign` 3.2.8 | sign the jar (with a throwaway key; needs `gpg`) |

`CHECKS` selects profiles and `GOALS` replaces `clean verify`. Anything installed goes to a separate
local repository under `target-repos/` that reads through to `~/.m2/repository`.

Tested with Maven 4.0.0-SNAPSHOT (4.0.x, be1e367) and Maven 3.10.2, Java 25.

| Profile | Maven 3 and Maven 4 default builder | Maven 4 `-b concurrent` (`-T1C` and `-T1`) |
| --- | --- | --- |
| `failsafe` | BUILD FAILURE | BUILD SUCCESS |
| `jacoco` | BUILD FAILURE | BUILD SUCCESS |
| `analyze` | BUILD FAILURE | BUILD SUCCESS |
| `gpg` | jar signed | BUILD SUCCESS, jar not signed |

With `CHECKS=failsafe GOALS="clean install"`, `-b concurrent` also installs the jar.

Without `clean`, `failsafe:verify` judges the previous run's results. The second build here fails
although its integration test passes:

```sh
export MVN=/path/to/maven-4/bin/mvn CHECKS=failsafe
./check.sh -b concurrent
GOALS=verify ./check.sh -b concurrent -DargLine=-Dit.pass=true
```

(`check.sh` reports that second build as OK, because it always expects the `failsafe` profile to fail.)

## Cause

In the Maven 4 lifecycle, `verify` contains `unit-test` and `integration-test`.
`BuildPlanExecutor.calculateLifecycleMappings` orders a contained phase between the `before:` and
`after:` steps of its container, but not relative to the container's own step. A goal bound to
`verify` is therefore only ordered after `before:verify`, that is after `validate`. In the build plan
(`-X`) the `verify` step of the `failsafe` profile has only `clean` as a predecessor.

## Workaround

Binding the goals to `after:verify` gives the right result with `-b concurrent` for all four
profiles. Maven 3 skips `after:` phases, so it then doesn't run them at all.
