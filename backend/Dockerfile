FROM python:3.12-slim

# Hindari pembuatan file .pyc dan pastikan log langsung tampil (real-time)
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1

WORKDIR /app

# Instal dependensi Python lebih dulu agar cache layer Docker optimal
COPY requirements.txt .
RUN pip install --upgrade pip && pip install -r requirements.txt

# Buat user non-root untuk keamanan produksi
RUN adduser --disabled-password --gecos "" appuser

# Salin seluruh kode backend
COPY --chown=appuser:appuser . .

USER appuser

# Gunakan port dinamis dari platform cloud (Railway/Render), default 8000
ENV PORT=8000
EXPOSE 8000

CMD ["sh", "-c", "uvicorn main:app --host 0.0.0.0 --port ${PORT} --proxy-headers --forwarded-allow-ips='*'"]
