#!/usr/bin/env bash
# Lance un script de test Godot pour l'intégration continue (GitHub Actions).
# Usage : bash tests/ci_run.sh <script.gd> "<ligne attendue en cas de succès>" [durée max en s]
# Échoue si Godot renvoie une erreur, si une erreur de script apparaît dans la sortie,
# si la ligne de succès est absente (test interrompu avant la fin), ou si le test dépasse
# la durée maximale : après une erreur d'exécution, Godot n'appelle jamais quit() et attend.
set -uo pipefail
script="$1"
expected="$2"
limit="${3:-2400}"
godot="${GODOT:-$RUNNER_TEMP/godot}"
log="$(mktemp)"

timeout -k 10 "$limit" "$godot" --headless --path . -s "$script" 2>&1 | tee "$log"
status=${PIPESTATUS[0]}

if [ "$status" -eq 124 ] || [ "$status" -eq 137 ]; then
	echo "::error title=$script::Arrêté au bout de ${limit} s (test bloqué, souvent après une erreur d'exécution)"
	grep -E "SCRIPT ERROR|at: " "$log" | head -n 6
	exit 1
fi

if grep -qE "SCRIPT ERROR|Parse Error" "$log"; then
	echo "::error title=$script::Erreur de script dans la sortie de Godot"
	exit 1
fi
if grep -q "ÉCHEC" "$log"; then
	echo "::error title=$script::$(grep "ÉCHEC" "$log" | head -n 5 | tr '\n' ' ')"
	exit 1
fi
if ! grep -qF "$expected" "$log"; then
	echo "::error title=$script::Ligne attendue absente : $expected"
	exit 1
fi
exit "$status"
