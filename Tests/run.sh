#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
node Legacy/test.js
node Tests/engine.test.js
node --check Resources/panel.js
node Tests/panel-bridge.test.js
