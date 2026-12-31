# Stage 1: install the dependencies in a virtual environment.
FROM python:3.14.11-slim-trixie AS build
# No pip in it: the pip of the Python image installs into it from outside.
RUN python -m venv --without-pip /venv
ENV PATH="/venv/bin:$PATH"
WORKDIR /srv
# Copied alone first: a code change does not reinstall the dependencies.
COPY requirements.txt .
RUN pip --python /venv install --no-cache-dir -r requirements.txt

# Stage 2: only for `make test`, never published.
FROM build AS test
COPY requirements-dev.txt .
RUN pip --python /venv install --no-cache-dir -r requirements-dev.txt
COPY . .
# Real trace ids in the tests, sent nowhere.
ENV OTEL_TRACES_EXPORTER=none OTEL_METRICS_EXPORTER=none OTEL_LOGS_EXPORTER=none
USER 10001:10001
# No cache: this user cannot write in /srv.
CMD ["opentelemetry-instrument", "python", "-m", "pytest", "-p", "no:cacheprovider"]

# Last stage, so the default one: the image we run and publish.
FROM python:3.14.11-slim-trixie
ENV PATH="/venv/bin:$PATH"
WORKDIR /srv
# The running app does not need pip, and pip contains an old setuptools with known flaws.
RUN pip uninstall --yes --root-user-action ignore pip
COPY --from=build /venv /venv
COPY app/ app/
# Numbers (user:group), so Kubernetes can check that it is not root. The files belong to root:
# the app cannot modify its own code.
USER 10001:10001
EXPOSE 8000
# The slim image has no curl. Kubernetes ignores this and uses its own probes.
HEALTHCHECK --interval=10s --timeout=3s --start-period=10s --retries=3 \
    CMD ["python", "-c", "import urllib.request as r; r.urlopen('http://127.0.0.1:8000/health', timeout=2)"]
# Only traces go through OpenTelemetry: metrics are scraped, and logs go to stdout.
# The address of Jaeger is given at run time (OTEL_EXPORTER_OTLP_ENDPOINT).
ENV OTEL_SERVICE_NAME=houmaops-api \
    OTEL_EXPORTER_OTLP_PROTOCOL=http/protobuf \
    OTEL_METRICS_EXPORTER=none \
    OTEL_LOGS_EXPORTER=none \
    OTEL_PYTHON_FASTAPI_EXCLUDED_URLS='/health$' \
    OTEL_PYTHON_ASGI_EXCLUDE_SPANS=send,receive
# A list, not a string: uvicorn is process 1 and receives the stop signal.
# opentelemetry-instrument sets up tracing, then replaces itself with uvicorn.
# --no-access-log: the app writes its own JSON line for each request.
# --no-proxy-headers: X-Forwarded-For is ignored, so no resident IP reaches the traces.
# --header: on every answer, errors included. The browser must trust the Content-Type, not guess.
CMD ["opentelemetry-instrument", "uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000", \
     "--no-access-log", "--no-proxy-headers", "--header", "X-Content-Type-Options:nosniff"]
