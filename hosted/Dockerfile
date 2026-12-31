# Hosted-agent container: adapter (Responses :8088) + OpenCode harness, versions pinned.
# linux/amd64 required by the platform; build with scripts/build-hosted-image.sh (az acr build).
# nodejs/npm are needed at RUNTIME too: OpenCode installs the custom provider npm package
# (@ai-sdk/openai) into its own cache on first turn inside the sandbox.
FROM python:3.13-slim

RUN apt-get update \
    && apt-get install -y --no-install-recommends nodejs npm git curl ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# harness pinned per Foundry blog guidance (config formats change between releases)
RUN npm install -g opencode-ai@1.19.6

WORKDIR /app
COPY requirements.txt ./
RUN pip install --no-cache-dir -r requirements.txt
COPY server.py opencode.json AGENTS.md ./

# config lives OUTSIDE $HOME: an uploaded opencode.json in the session home must not
# override the adapter's provider/MCP config (untrusted-uploader risk, see blog).
ENV OPENCODE_CONFIG=/app/opencode.json \
    PYTHONNOUSERSITE=1 \
    HOME=/home/session

EXPOSE 8088
CMD ["python", "server.py"]
