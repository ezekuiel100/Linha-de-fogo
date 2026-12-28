#!/usr/bin/env bash
# Um robô joga a missão várias vezes ao mesmo tempo, para medir a dificuldade.
# Uso: GODOT=/caminho/do/godot_console.exe tests/bot.sh [partidas] [erro de mira] [bot|tank_bot|chopper_bot|jet_bot] [arma, de 0 a 4] [dificuldade, de 0 a 3]
cd "$(dirname "$0")/.." || exit 1
GODOT="${GODOT:-godot_console}"
for ((i = 0; i < ${1:-6}; i++)); do
	timeout 55 "$GODOT" --headless --fixed-fps 60 --path . "res://tests/${3:-bot}.tscn" -- --test --erro="${2:-0.022}" --arma="${4:-0}" --nivel="${5:-1}" 2>&1 | grep -E "BOT|SCRIPT ERROR|Parse Error|\.gd:" &
done
wait
