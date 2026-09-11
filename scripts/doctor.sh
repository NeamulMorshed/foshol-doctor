#!/usr/bin/env bash
# Checks a developer machine against plan §8.2. Exit 1 if anything is missing.
set -u
fail=0
check() {
  if eval "$2" >/dev/null 2>&1; then printf '  ok    %s\n' "$1"
  else printf '  FAIL  %s  ->  %s\n' "$1" "$3"; fail=1; fi
}
want=$(sed -n 's/.*"flutter": *"\([^"]*\)".*/\1/p' .fvmrc)
check "fvm installed"            "command -v fvm"                                   "brew tap leoafarias/fvm && brew install fvm"
check "Flutter $want via fvm"    "fvm flutter --version | grep -q \"Flutter $want\"" "fvm install $want"
check "JDK >= 17 active"         "java -version 2>&1 | grep -Eq 'version \"(1[7-9]|[2-9][0-9])'" "export JAVA_HOME to the Android Studio JBR"
check "adb on PATH"              "command -v adb"                                   "add \$ANDROID_HOME/platform-tools to PATH"
check "Docker daemon running"    "docker info"                                      "start Docker Desktop"
check "uv installed"             "command -v uv"                                    "see https://docs.astral.sh/uv/"
check "Python 3.12 via uv"       "uv python find 3.12"                              "uv python install 3.12"
check "gitleaks installed"       "command -v gitleaks"                              "brew install gitleaks"
check "pre-commit hooks"         "test -f .git/hooks/pre-commit"                    "pre-commit install"
check "low-end AVD present"      "emulator -list-avds | grep -qx fd_lowend_2gb"     "see plan §8.1"
exit $fail
