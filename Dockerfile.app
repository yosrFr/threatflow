FROM python:3.11-slim

# Postgres server lives in this same container so the whole module
# (app + db + schema) is self-contained and portable.
RUN apt-get update && \
    apt-get install -y postgresql postgresql-contrib && \
    rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY ../threatflow ./threatflow/
RUN pip install --no-cache-dir -r threatflow/requirements.txt

COPY entrypoint-app.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

EXPOSE 8000 5432

ENTRYPOINT ["/entrypoint.sh"]
