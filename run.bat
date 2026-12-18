@echo off
REM One-click start on Windows. First run creates a virtual environment and installs packages.
cd /d %~dp0
if not exist .venv (
  python -m venv .venv
  call .venv\Scripts\activate
  pip install -r requirements.txt
) else (
  call .venv\Scripts\activate
)
if not exist .env copy .env.example .env
echo Open http://localhost:8000 in your browser
python -m uvicorn backend.app:app --host 0.0.0.0 --port 8000 --reload
