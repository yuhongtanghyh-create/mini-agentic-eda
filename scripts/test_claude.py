"""Sanity check: confirm Anthropic API is reachable.

Usage:
    pip3 install --user anthropic
    export ANTHROPIC_API_KEY="sk-ant-..."
    python3 scripts/test_claude.py
"""

import os
import sys


DEFAULT_MODEL = os.environ.get("ANTHROPIC_MODEL", "claude-opus-4-8")


def main() -> int:
    if not os.environ.get("ANTHROPIC_API_KEY"):
        print("ERROR: ANTHROPIC_API_KEY is not set. "
              "Add `export ANTHROPIC_API_KEY=sk-ant-...` to ~/.bashrc and re-source.",
              file=sys.stderr)
        return 2

    try:
        from anthropic import Anthropic
    except ImportError:
        print("ERROR: anthropic SDK not installed. Run: pip3 install --user anthropic",
              file=sys.stderr)
        return 2

    client = Anthropic()
    msg = client.messages.create(
        model=DEFAULT_MODEL,
        max_tokens=64,
        messages=[{"role": "user",
                   "content": "Reply with exactly: API connectivity OK"}],
    )
    text = msg.content[0].text
    print(text)
    return 0 if "OK" in text else 1


if __name__ == "__main__":
    sys.exit(main())
