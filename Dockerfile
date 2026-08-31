# syntax=docker/dockerfile:1

FROM python:3.12-slim

# uv installs from the committed lockfile for reproducible, cached builds.
COPY --from=ghcr.io/astral-sh/uv:latest /uv /uvx /bin/

WORKDIR /app

# Install deps against the lockfile first so dependency layers cache
# independently of source changes.
COPY pyproject.toml uv.lock README.md ./
RUN uv sync --frozen --no-dev --no-install-project

# App source, then install the project itself (registers the
# monarch-mcp-server console script). login_setup.py is included so the
# one-time interactive auth step (see below) can run inside this same image.
COPY src ./src
COPY login_setup.py ./
RUN uv sync --frozen --no-dev

ENV PATH="/app/.venv/bin:$PATH"

# No system keyring is available in a container, so auth falls back to a
# token file under $HOME/.monarch-mcp-server (see secure_session.py). Mount
# a volume at $HOME so the session survives container restarts, and run
# `login_setup.py` once against that same volume to authenticate before
# pointing ToolHive at this image.
ENV HOME=/data
RUN mkdir -p /data && chown -R nobody:nogroup /data
USER nobody

# stdio MCP server: ToolHive drives it over stdin/stdout. No env vars are
# required at runtime — auth comes from the session file under $HOME.
ENTRYPOINT ["monarch-mcp-server"]
