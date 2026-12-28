FROM python:3.10-slim

# ffmpeg: required by librosa to decode .webm audio from browsers
# libgomp1: required by tflite-runtime's native OpenMP extensions
RUN apt-get update && apt-get install -y --no-install-recommends \
        ffmpeg \
        libgomp1 \
        libsndfile1 \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY server.py .

# Compile the audio code now and keep it in the image. Otherwise every start
# recompiles it, and the first Sound ID takes about 40 seconds. "generic" makes
# the compiled code work on whichever machine Railway runs it on.
ENV NUMBA_CACHE_DIR=/app/.numba_cache NUMBA_CPU_NAME=generic
RUN python -c "import server; server.warm_up()"

# Railway injects $PORT at runtime
CMD ["sh", "-c", "uvicorn server:app --host 0.0.0.0 --port ${PORT:-5001}"]
