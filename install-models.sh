#!/usr/bin/env bash
# Installs the coding models listed in models.txt (Mac / Linux).
#   ./install-models.sh          -> core models only
#   ./install-models.sh --full   -> core + optional models (large downloads!)
command -v ollama >/dev/null || { echo "Ollama is not installed. Get it from https://ollama.com, start it, then re-run."; exit 1; }
here="$(cd "$(dirname "$0")" && pwd)"
while read -r tier name size rest; do
  case "$tier" in ""|\#*) continue;; esac
  if [ "$tier" = core ] || [ "$1" = "--full" ]; then echo "Pulling $name ($size)..."; ollama pull "$name"; fi
done < "$here/models.txt"
ollama list
