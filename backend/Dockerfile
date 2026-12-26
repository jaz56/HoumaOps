# Stage 1: install the dependencies in a virtual environment.
FROM python:3.14.11-slim-trixie AS build
RUN python -m venv /venv
ENV PATH="/venv/bin:$PATH"
WORKDIR /srv
# Copied alone first: a code change does not reinstall the dependencies.
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Stage 2: only for `make test`, never published.
FROM build AS test
COPY requirements-dev.txt .
RUN pip install --no-cache-dir -r requirements-dev.txt
COPY . .
CMD ["python", "-m", "pytest"]

# Last stage, so the default one: the image we run and publish.
FROM python:3.14.11-slim-trixie
ENV PATH="/venv/bin:$PATH"
WORKDIR /srv
COPY --from=build /venv /venv
COPY app/ app/
# Numbers (user:group), so Kubernetes can check that it is not root. The files belong to root:
# the app cannot modify its own code.
USER 10001:10001
EXPOSE 8000
# The slim image has no curl. Kubernetes ignores this and uses its own probes.
HEALTHCHECK --interval=10s --timeout=3s --start-period=10s --retries=3 \
    CMD ["python", "-c", "import urllib.request as r; r.urlopen('http://127.0.0.1:8000/health', timeout=2)"]
# A list, not a string: uvicorn is process 1 and receives the stop signal.
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
