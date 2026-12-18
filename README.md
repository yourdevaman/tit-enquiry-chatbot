# Computer Vision-Based College Enquiry Chatbot

A chatbot for **Technocrats Institute of Technology (TIT), Bhopal** that answers student enquiries from:

- **Typed questions**: courses, fees, eligibility, admission, placements, hostel, transport, contacts
- **Notice photos**: reads a circular with OCR and answers questions such as "When do the exams start?"
- **ID card photos**: reads the enrolment number and branch, then personalises answers
- **Campus building photos**: recognises buildings once you train the model on your own campus photos

Everything runs on your laptop. No paid API is needed.

---

## 1. Setup (one time, about 10 minutes)

### Install Python and Tesseract OCR

1. **Python 3.10 or newer**: https://www.python.org/downloads/ (on Windows, tick **"Add Python to PATH"** during installation).
2. **Tesseract OCR** (the engine that reads text from images):
   - **Windows**: install from https://github.com/UB-Mannheim/tesseract/wiki (keep the default path).
     If the chatbot says Tesseract isn't found, add this line to `.env`:
     `TESSERACT_CMD=C:\Program Files\Tesseract-OCR\tesseract.exe`
   - **Ubuntu**: `sudo apt install tesseract-ocr`
   - **macOS**: `brew install tesseract`

### Start the chatbot

- **Windows**: double-click `run.bat`
- **macOS / Linux**: `./run.sh`

The first start installs the packages. Then open **http://localhost:8000** in your browser.

<details><summary>Manual start (any OS)</summary>

```bash
python -m venv .venv
# Windows: .venv\Scripts\activate     macOS/Linux: source .venv/bin/activate
pip install -r requirements.txt
copy .env.example .env        # macOS/Linux: cp .env.example .env
python -m uvicorn backend.app:app --reload
```
</details>

### Try it

- Click a suggested question, or type your own.
- Click the paperclip icon and upload `tests/samples/notice.png`, then ask *"When do the exams start?"*
- Upload `tests/samples/id_card.png`: your profile appears in the sidebar.
- On a phone connected to the same Wi-Fi, open `http://<your-laptop-IP>:8000` and use the camera button.

---

## 2. How it works

```
 Web UI (HTML/JS: text, image upload, phone camera)
        │  POST /api/chat
        ▼
 FastAPI backend ── image? ──► OCR (OpenCV clean-up + Tesseract)
        │                         │
        │                    Image router ──► notice   → notice Q&A (finds the right lines and dates)
        │                                 ├─► id_card  → ID parser (enrolment no., branch, batch)
        │                                 └─► building → YOLOv8 landmark model (after training)
        ▼
 Intent detection + retrieval (TF-IDF or Sentence-BERT) over backend/kb/knowledge_base.json
        ▼
 Answer: built from the retrieved entries (default)  or  an LLM (Gemini / Ollama) given only that data
        ▼
 Reply + sources + "How I answered" steps
```

| File | What it does |
|---|---|
| `backend/app.py` | API routes and the main chat logic |
| `backend/modules/ocr.py` | Finds the page in the photo, flattens it, removes shadows and glare, straightens it, then runs Tesseract |
| `backend/modules/vision.py` | Image router, notice reader, ID card parser and landmark model |
| `backend/modules/retriever.py` | Intent detection and knowledge-base search |
| `backend/modules/llm.py` | Optional Gemini or Ollama answer writer, with a safe fallback |
| `backend/kb/knowledge_base.json` | The college data the bot answers from. **Edit this to update answers.** |
| `frontend/` | Chat page (`/`) and admin page (`/admin`) |
| `training/` | Scripts to train the campus-building recogniser |
| `tests/` | Automated tests (TC1–TC7 from the presentation) and sample images |

### OCR preprocessing steps (useful for your viva)

1. **Page detection**: finds the largest bright quadrilateral (the paper) and applies a perspective warp.
2. **Upscaling**: small photos are enlarged to about 1600 px so the letters are big enough to read.
3. **Denoising**: non-local means filter.
4. **Illumination correction**: the image is divided by a heavily blurred copy of itself, which removes shadows and low light.
5. **Otsu binarisation**: converts the image to black and white.
6. **Deskew**: tries rotations from −15° to +15° and keeps the one with the sharpest row profile.
7. **Tesseract** (LSTM engine). Words with confidence below 30% are dropped.

---

## 3. Make it smarter (optional)

### Use an LLM for natural answers
Edit `.env`:
- **Gemini (free tier)**: get a key at https://aistudio.google.com/app/apikey, then set `LLM_PROVIDER=gemini` and `GEMINI_API_KEY=...`
- **Ollama (fully offline)**: install https://ollama.com, run `ollama pull llama3.1`, then set `LLM_PROVIDER=ollama`

The LLM only sees the retrieved college data and the notice text, and is told not to make up facts. If it fails, the bot automatically falls back to the built-in answer.

### Semantic search
Run `pip install sentence-transformers`, then set `EMBEDDINGS=sbert` in `.env`. The first run downloads a small model (about 90 MB).

### Recognise your campus buildings
1. Take 80–150 photos of each building, from different angles and at different times of day.
2. Put them in `training/raw_photos/<building_name>/`.
3. Run `python training/split_dataset.py training/raw_photos`
4. Run `pip install ultralytics`, then `python training/train_landmarks.py`. A GPU or Google Colab is recommended.
5. Fill in `backend/kb/buildings.json` (name, description and directions for each folder), then restart the server.

### Update college information
- Open **http://localhost:8000/admin**, set `ADMIN_TOKEN` in `.env`, and add or edit entries. They are searchable immediately.
- Or edit `backend/kb/knowledge_base.json` directly and restart the server.

> The included data was collected from public sources (technocratsgroup.edu.in and Careers360) in December 2026.
> **Verify fees, seats and dates with the TIT admission office** before demonstrating or deploying.

---

## 4. Testing

```bash
pytest -v
```
21 automated tests cover: text FAQs, paraphrased questions, intent detection, the notice photo, a dark and tilted notice photo, the ID card, a building photo without a trained model, out-of-scope questions, the admin token and adding knowledge-base entries, and invalid uploads.

To regenerate the sample images, run `python tests/make_samples.py`.

---

## 5. API

| Method | Path | Body | Returns |
|---|---|---|---|
| GET | `/api/health` | – | status, number of entries, modes |
| POST | `/api/chat` | multipart: `message`, `image` (optional), `profile` (JSON) | `answer`, `sources`, `pipeline`, `image_type`, `extracted_text`, `notice`, `profile`, `ms` |
| GET | `/api/admin/entries` | – | all knowledge-base entries |
| POST | `/api/admin/entries` | JSON entry + `X-Admin-Token` header | `{ok, entries}` |

Interactive API docs: **http://localhost:8000/docs**

## 6. Deploy

```bash
docker build -t tit-chatbot .
docker run -p 8000:8000 --env-file .env tit-chatbot
```
Works on Render, Railway or an AWS EC2 instance (use the Docker option).

## Privacy
ID card and notice images are processed in memory and are **not saved**. The parsed profile stays in the browser tab (sessionStorage) and is cleared when you click "Forget my ID details" or close the tab.
