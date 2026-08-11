#!/bin/sh
set -e

ollama serve &
SERVER_PID=$!

# Give the server a moment to come up before pulling
sleep 3

# Thanks to the ollama_data volume, this only actually downloads on the
# very first run — later restarts find the model already present.
ollama pull "${OLLAMA_MODEL:-mistral-nemo}"

wait $SERVER_PID