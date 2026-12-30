#!/bin/sh
# Game rules (node) and key handling + screenshots (Qt 5 qmltestrunner).
set -e
cd "$(dirname "$0")/.."
node tests/logic.test.js
# Nix installs do not tell Qt where its plugins and QML modules are.
if [ -z "$QT_PLUGIN_PATH" ] && [ -d /nix/store ]; then
    for d in /nix/store/*qtbase-5*-bin/lib/qt-5*/plugins; do [ -d "$d" ] && export QT_PLUGIN_PATH="$d"; done
    for d in /nix/store/*qtdeclarative-5*-bin/lib/qt-5*/qml; do [ -d "$d" ] && export QML2_IMPORT_PATH="$d"; done
fi
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software qmltestrunner -input tests
