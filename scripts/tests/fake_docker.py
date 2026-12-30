#!/usr/bin/env python3
"""Small registry double: persist tags and simulate failures between release steps."""
import hashlib
import json
import os
from pathlib import Path
import sys

path = Path(os.environ["FAKE_REGISTRY"])
state = json.loads(path.read_text())
args = sys.argv[1:]
assert args[:2] == ["buildx", "imagetools"], args
operation = args[2]
if operation == "inspect":
    ref = args[3]
    error = state.get("errors", {}).get(ref)
    if error:
        sys.exit(error)
    digest = state["tags"].get(ref)
    if digest is None:
        sys.exit(f"ERROR: {ref}: not found")
    print(json.dumps({"digest": digest}))
elif operation == "create":
    tags, sources = [], []
    i = 3
    while i < len(args):
        if args[i] == "--tag":
            tags.append(args[i + 1])
            i += 2
        else:
            sources.append(args[i])
            i += 1
    if len(sources) == 1 and "@" in sources[0]:
        digest = sources[0].split("@", 1)[1]
        assert digest in state["tags"].values(), "unknown digest"
    else:
        content = " ".join(state["tags"][ref] for ref in sources)
        digest = "sha256:" + hashlib.sha256(content.encode()).hexdigest()
    state.setdefault("writes", []).append({"tags": tags, "sources": sources})
    for tag in tags:
        state["tags"][tag] = digest
        if tag == state.get("fail_after_tag"):
            path.write_text(json.dumps(state))
            sys.exit("simulated connection loss after registry accepted tag")
    path.write_text(json.dumps(state))
else:
    raise AssertionError(args)
