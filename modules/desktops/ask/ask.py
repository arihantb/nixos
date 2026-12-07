"""Quick answers from an AI model, for the SUPER+S search box (and the terminal).

    ask "find files over 100MB"        the answer, as plain text
    ask --jsonl "..."                  one JSON object per line: {"t": text} chunks,
                                       then {"done": true} or {"error": "..."}
    ask --backend openai "..."         ask a given model
    ask --backends                     line 1: the models to switch between (claude
                                       gemini openai); line 2: the default one

Models (the default is the first that is set up, fastest first: gemini, claude, openai):
    claude     Claude API if a key is in $ANTHROPIC_API_KEY or ~/.config/quick-ask/anthropic-key,
               else the Claude Code CLI with your claude.ai login (no key, but ~10 s)
    gemini     Gemini API; key in $GEMINI_API_KEY or ~/.config/quick-ask/gemini-key
    openai     OpenAI API; key in $OPENAI_API_KEY or ~/.config/quick-ask/openai-key
`--backend anthropic` / `--backend cli` force one Claude route. QUICK_ASK_BACKEND picks
the default; QUICK_ASK_GEMINI_MODEL, QUICK_ASK_CLAUDE_MODEL, QUICK_ASK_CLI_MODEL and
QUICK_ASK_OPENAI_MODEL change the model.
"""

import json
import os
import shutil
import subprocess
import sys
import urllib.error
import urllib.request
from pathlib import Path

SYSTEM = """You are the answer box of a Linux desktop search bar. The user runs NixOS (flakes) with Hyprland, zsh and kitty, and wants the answer, not a conversation.

Reply with only the answer: no greeting, no preamble, no restating the question, no closing offer.
- A command, snippet or config: a fenced code block with a language tag, ready to paste. Give the one best way; add a second only when it differs in a way that matters. At most one short line of explanation, and only when the code is not self-explanatory.
- Installing software on NixOS: the declarative line for configuration.nix (environment.systemPackages = [ pkgs.<name> ];), then `nix shell nixpkgs#<name>` for a one-off. Use the real attribute name.
- A fact: one line.
- Anything else: as short as gets it right; short bullets, never paragraphs."""

CONFIG = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "quick-ask"


def key(env, file):
    if os.environ.get(env):
        return os.environ[env].strip()
    try:
        return (CONFIG / file).read_text().strip() or None
    except OSError:
        return None


# ---- Gemini (REST, server-sent events) ----


def gemini(query, emit):
    model = os.environ.get("QUICK_ASK_GEMINI_MODEL", "gemini-flash-latest")
    url = f"https://generativelanguage.googleapis.com/v1beta/models/{model}:streamGenerateContent?alt=sse"
    body = {
        "systemInstruction": {"parts": [{"text": SYSTEM}]},
        "contents": [{"role": "user", "parts": [{"text": query}]}],
        "generationConfig": {"maxOutputTokens": 2048, "thinkingConfig": {"thinkingBudget": 0}},
    }

    def post(body):
        req = urllib.request.Request(
            url,
            data=json.dumps(body).encode(),
            headers={"Content-Type": "application/json", "x-goog-api-key": key("GEMINI_API_KEY", "gemini-key")},
        )
        return urllib.request.urlopen(req, timeout=60)

    try:
        resp = post(body)
    except urllib.error.HTTPError as e:
        if e.code != 400:
            raise
        # A model that must think rejects a zero budget: let it choose.
        del body["generationConfig"]["thinkingConfig"]
        resp = post(body)

    with resp:
        for line in resp:
            line = line.decode().strip()
            if not line.startswith("data:"):
                continue
            chunk = json.loads(line[5:])
            for cand in chunk.get("candidates", []):
                for part in cand.get("content", {}).get("parts", []):
                    if part.get("text") and not part.get("thought"):
                        emit(part["text"])


# ---- OpenAI (Chat Completions REST, server-sent events) ----


def openai(query, emit):
    body = {
        "model": os.environ.get("QUICK_ASK_OPENAI_MODEL", "gpt-5-mini"),
        "messages": [{"role": "system", "content": SYSTEM}, {"role": "user", "content": query}],
        "stream": True,
        "reasoning_effort": "minimal",  # short lookups: first words as soon as possible
    }

    def post(body):
        req = urllib.request.Request(
            "https://api.openai.com/v1/chat/completions",
            data=json.dumps(body).encode(),
            headers={
                "Content-Type": "application/json",
                "Authorization": f"Bearer {key('OPENAI_API_KEY', 'openai-key')}",
            },
        )
        return urllib.request.urlopen(req, timeout=60)

    try:
        resp = post(body)
    except urllib.error.HTTPError as e:
        if e.code != 400:
            raise
        # A model without reasoning rejects the effort setting: ask without it.
        del body["reasoning_effort"]
        resp = post(body)

    with resp:
        for line in resp:
            line = line.decode().strip()
            if not line.startswith("data:") or line == "data: [DONE]":
                continue
            for choice in json.loads(line[5:]).get("choices", []):
                text = (choice.get("delta") or {}).get("content")
                if text:
                    emit(text)


# ---- Claude API (Anthropic SDK) ----


def anthropic(query, emit):
    import anthropic as sdk  # only loaded for this backend: it is slow to import

    client = sdk.Anthropic(api_key=key("ANTHROPIC_API_KEY", "anthropic-key"))
    with client.messages.stream(
        model=os.environ.get("QUICK_ASK_CLAUDE_MODEL", "claude-haiku-5-5"),
        max_tokens=4096,
        system=SYSTEM,
        # Short lookups: no thinking, least effort, first words as soon as possible.
        thinking={"type": "disabled"},
        output_config={"effort": "low"},
        messages=[{"role": "user", "content": query}],
    ) as stream:
        for text in stream.text_stream:
            emit(text)
        if stream.get_final_message().stop_reason == "refusal":
            emit("\n\n(declined)")


# ---- Claude Code CLI (claude.ai login) ----


def claude_cli(query, emit):
    env = {k: v for k, v in os.environ.items() if not k.startswith("CLAUDE_CODE_") and k != "CLAUDECODE"}
    env.update(MAX_THINKING_TOKENS="0", CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC="1", DISABLE_AUTOUPDATER="1")
    proc = subprocess.Popen(
        [
            "claude", "-p",
            "--model", os.environ.get("QUICK_ASK_CLI_MODEL", "haiku"),
            "--tools", "",
            "--strict-mcp-config",
            "--setting-sources", "",
            "--disable-slash-commands",
            "--no-session-persistence",
            "--system-prompt", SYSTEM,
            "--output-format", "stream-json", "--verbose", "--include-partial-messages",
            query,
        ],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        stdin=subprocess.DEVNULL,
        env=env,
        cwd=str(Path.home()),
        text=True,
    )
    error = None
    for line in proc.stdout:
        try:
            ev = json.loads(line)
        except ValueError:
            continue
        if ev.get("type") == "stream_event":
            delta = ev["event"].get("delta", {})
            if delta.get("type") == "text_delta":
                emit(delta["text"])
        elif ev.get("type") == "result" and ev.get("is_error"):
            error = ev.get("result") or "claude failed"
    proc.wait()
    if error or proc.returncode:
        raise RuntimeError(error or proc.stderr.read().strip() or f"claude exited {proc.returncode}")


BACKENDS = {
    "gemini": (gemini, lambda: key("GEMINI_API_KEY", "gemini-key")),
    "anthropic": (anthropic, lambda: key("ANTHROPIC_API_KEY", "anthropic-key")),
    "cli": (claude_cli, lambda: shutil.which("claude")),
    "openai": (openai, lambda: key("OPENAI_API_KEY", "openai-key")),
}

# What the box switches between (Tab), in this order.
CHOICES = ["claude", "gemini", "openai"]
# Where each key goes, for the "no key" message.
KEY_HINT = {
    "gemini": "~/.config/quick-ask/gemini-key",
    "openai": "~/.config/quick-ask/openai-key",
    "anthropic": "~/.config/quick-ask/anthropic-key",
    "cli": "install claude, or a key in ~/.config/quick-ask/anthropic-key",
}


def resolve(name):
    """A choice's backend: "claude" is the API when it has a key, else the CLI."""
    if name == "claude":
        return "anthropic" if BACKENDS["anthropic"][1]() else "cli"
    return name


def ready(name):
    return BACKENDS[resolve(name)][1]()


def default():
    for name in ("gemini", "claude", "openai"):  # fastest first
        if ready(name):
            return name
    return "claude"


def main():
    args = sys.argv[1:]
    jsonl = "--jsonl" in args
    args = [a for a in args if a != "--jsonl"]
    backend = os.environ.get("QUICK_ASK_BACKEND")
    if args[:1] == ["--backends"]:
        print(" ".join(CHOICES))
        print(backend if backend in CHOICES else default())
        return 0
    if args[:1] == ["--backend"] and len(args) > 1:
        backend, args = args[1], args[2:]
    query = " ".join(args).strip()
    if not query:
        print(__doc__.strip(), file=sys.stderr)
        return 2

    def out(obj, text):
        if jsonl:
            print(json.dumps(obj), flush=True)
        else:
            print(text, end="", flush=True)

    backend = backend or default()
    if backend not in BACKENDS and backend not in CHOICES:
        out({"error": f"{backend}: unknown model (claude, gemini or openai)"}, f"{backend}: unknown model\n")
        return 1
    run = resolve(backend)
    if not BACKENDS[run][1]():
        out({"error": f"{backend}: no key; put one in {KEY_HINT[run]}"}, f"{backend}: no key ({KEY_HINT[run]})\n")
        return 1

    try:
        BACKENDS[run][0](query, lambda t: out({"t": t}, t))
    except Exception as e:  # shown in the box instead of a traceback
        msg = str(e)
        if isinstance(e, urllib.error.HTTPError):
            msg = f"{e.code} {e.reason}: {e.read().decode(errors='replace')[:300]}"
        out({"error": f"{backend}: {msg}"}, f"\n{backend}: {msg}\n")
        return 1
    out({"done": True}, "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
