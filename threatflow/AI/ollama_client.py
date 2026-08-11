import logging
import time
import os

import requests

from threatflow.AI.prompt_builder import SYSTEM_PROMPT

OLLAMA_URL = os.environ.get("OLLAMA_URL", "http://ollama:11434/api/chat")
DEFAULT_MODEL = os.environ.get("OLLAMA_MODEL", "mistral-nemo")

# Cap context to what you actually need. Tune this to your real usage
# (system prompt + item context + a handful of follow-ups). Lower this if
# your conversations are short, raise it if you see the model losing track.
NUM_CTX = 4096

logger = logging.getLogger("ollama_client")
logger.setLevel(logging.INFO)

# Attach a handler directly to this logger so it prints to console
# regardless of how the rest of the app (e.g. uvicorn) configures logging.
# Avoids duplicate handlers if this module gets reloaded.
if not logger.handlers:
    _handler = logging.StreamHandler()
    _handler.setFormatter(logging.Formatter("%(asctime)s | %(name)s | %(message)s"))
    logger.addHandler(_handler)
    logger.propagate = False


def generate_text(conversation: list) -> str:
    messages = [{"role": "system", "content": SYSTEM_PROMPT}] + conversation

    request_start = time.perf_counter()
    response = requests.post(
        OLLAMA_URL,
        json={
            "model": DEFAULT_MODEL,
            "messages": messages,
            "stream": False,
            "options": {
                "num_ctx": NUM_CTX
            },
        },
    )
    response.raise_for_status()
    wall_time_s = time.perf_counter() - request_start

    data = response.json()
    _log_eval_stats(data, wall_time_s)

    return data["message"]["content"]


def _log_eval_stats(data: dict, wall_time_s: float) -> None:
    """Logs prefill/generation speed from Ollama's response metadata.

    Ollama returns these fields (durations in nanoseconds):
      - prompt_eval_count / prompt_eval_duration -> prefill (reading the prompt)
      - eval_count / eval_duration -> generation (writing the reply)
      - total_duration -> full request time on the Ollama side
    """
    prompt_eval_count = data.get("prompt_eval_count", 0)
    prompt_eval_duration_s = data.get("prompt_eval_duration", 0) / 1e9
    eval_count = data.get("eval_count", 0)
    eval_duration_s = data.get("eval_duration", 0) / 1e9
    total_duration_s = data.get("total_duration", 0) / 1e9

    prompt_tok_per_sec = prompt_eval_count / prompt_eval_duration_s if prompt_eval_duration_s > 0 else 0
    gen_tok_per_sec = eval_count / eval_duration_s if eval_duration_s > 0 else 0

    logger.info(
        "ollama stats | prefill: %d tok in %.2fs (%.1f tok/s) | "
        "generate: %d tok in %.2fs (%.1f tok/s) | "
        "ollama total: %.2fs | wall clock (incl. network): %.2fs",
        prompt_eval_count,
        prompt_eval_duration_s,
        prompt_tok_per_sec,
        eval_count,
        eval_duration_s,
        gen_tok_per_sec,
        total_duration_s,
        wall_time_s,
    )
