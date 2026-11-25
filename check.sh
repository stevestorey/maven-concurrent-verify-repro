#!/bin/sh
# Runs the build once per plugin profile and reports whether the goal bound to verify did its job.
# failsafe, jacoco and analyze must fail the build; gpg must pass it and sign the jar.
# Installs go to a separate local repository under target-repos/, which reads through to
# ~/.m2/repository, so they never touch the real local repository. gpg signs with a throwaway key.
# Usage: [MVN=mvn4] [CHECKS="failsafe jacoco analyze gpg"] [GOALS="clean verify"] ./check.sh [extra maven args...]
#   e.g. MVN=mvn4 ./check.sh -b concurrent -T1C
set -u
cd "$(dirname "$0")"
MVN=${MVN:-mvn}
CHECKS=${CHECKS:-failsafe jacoco analyze gpg}
GOALS=${GOALS:-clean verify}
OUT=$PWD/target-repos
mkdir -p "$OUT"
rm -rf "$OUT/local/example"
GPG_DIR=
trap '[ -z "$GPG_DIR" ] || { GNUPGHOME="$GPG_DIR" gpgconf --kill gpg-agent; rm -rf "$GPG_DIR"; }' EXIT
broken=0
for check in $CHECKS; do
    if [ "$check" = gpg ]; then
        GPG_DIR=$(mktemp -d) # created with mode 0700, which gpg requires
        export GNUPGHOME="$GPG_DIR"
        if ! gpg --batch --quiet --passphrase '' --quick-gen-key 'Throwaway <test@example.invalid>' ed25519 sign never 2>"$OUT/gpg-key.log"; then
            echo "gpg       SKIPPED - could not create a key (see $OUT/gpg-key.log)"
            continue
        fi
    fi
    log=$OUT/$check.log
    # shellcheck disable=SC2086
    "$MVN" -B $GOALS -P"$check" \
        -Dmaven.repo.local="$OUT/local" \
        -Dmaven.repo.local.tail="$HOME/.m2/repository" \
        "$@" > "$log" 2>&1 < /dev/null
    status=$?
    # Any other failure must not count as the goal having caught its problem
    case $check in
        failsafe) want=1; goal=maven-failsafe-plugin:.*:verify ;;
        jacoco) want=1; goal=jacoco-maven-plugin:.*:check ;;
        analyze) want=1; goal=maven-dependency-plugin:.*:analyze-only ;;
        gpg) want=0; goal= ;;
    esac
    result=UNEXPECTED
    if [ $want -eq 1 ]; then
        if [ $status -eq 0 ]; then
            result=BROKEN
        elif grep -q "Failed to execute goal .*$goal" "$log"; then
            result=OK
        fi
        detail="exit code $status (expected non-zero from $check)"
    else
        signed=$(find target -name '*.jar.asc' | wc -l)
        if [ $status -eq 0 ] && [ "$signed" -gt 0 ]; then
            result=OK
        elif [ $status -eq 0 ]; then
            result=BROKEN
        fi
        detail="exit code $status, $signed jar signatures (expected 1)"
    fi
    [ $result = OK ] || broken=1
    printf '%-9s %s - %s\n' "$check" "$result" "$detail"
done
installed=$(find "$OUT/local/example" -name '*.jar' 2>/dev/null | wc -l)
case " $GOALS " in *" install "*) echo "jars installed: $installed" ;; esac
[ $broken -eq 0 ] || exit 2
