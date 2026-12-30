#!/usr/bin/env bash
# Roda as partes do teste ao mesmo tempo, sem janela e em tempo acelerado.
# Uso: GODOT=/caminho/do/godot_console.exe tests/run.sh
cd "$(dirname "$0")/.." || exit 1
GODOT="${GODOT:-godot_console}"
mkdir -p tests/out
# Sem isto, o Godot importaria as capturas de tela como recursos do jogo.
touch tests/out/.gdignore
pids=()
parts=(effects impact night_impact squad night_squad roster weather shadow city night_city quarantine night_mission night_plains night_jungle night_sea night_tank night_chopper night_jet movement shooting pistol arsenal hands grenade stealth combat tactics kinds voices mission antenna patrol boat handling tank crew flak plains chopper missile jungle jet jet_safety dogfight sea fps options restart base career secrets dossiers)
for p in "${parts[@]}"; do
	flags=()
	[[ $p == night_* ]] && flags+=(--night)
	timeout 120 "$GODOT" --headless --fixed-fps 60 --path . res://tests/smoke.tscn -- --test --part="${p#night_}" "${flags[@]}" > "tests/out/$p.log" 2>&1 &
	pids+=($!)
done
parts+=(deployment)
timeout 120 "$GODOT" --headless --fixed-fps 60 --path . res://tests/deployment.tscn -- --test > tests/out/deployment.log 2>&1 &
pids+=($!)
for p in menu tank heli jet; do
	parts+=("training_$p")
	timeout 120 "$GODOT" --headless --fixed-fps 60 --path . res://tests/training.tscn -- --test --part="$p" > "tests/out/training_$p.log" 2>&1 &
	pids+=($!)
done
status=0
for i in "${!parts[@]}"; do
	wait "${pids[$i]}" || status=1
	grep -qE "SCRIPT ERROR|FALHA|Parse Error" "tests/out/${parts[$i]}.log" && status=1
	echo "== ${parts[$i]}"
	grep -v -e '^Godot Engine' -e '^$' "tests/out/${parts[$i]}.log"
done
exit $status
