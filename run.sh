#!/usr/bin/env bash
# One-click start on macOS / Linux. First run creates a virtual environment and installs packages.
set -e
cd "$(dirname "$0")"
if [ ! -d .venv ]; then
  python3 -m venv .venv
  . .venv/bin/activate
  pip install -r requirements.txt
else
  . .venv/bin/activate
fi
[ -f .env ] || cp .env.example .env
echo "Open http://localhost:8000 in your browser"
python -m uvicorn backend.app:app --host 0.0.0.0 --port 8000 --reload
