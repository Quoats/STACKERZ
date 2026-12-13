"""Hides the secret hats (secret_hat gifts) in a few levels' bonus rooms. Safe to
re-run: a level that already has its gift is left alone, and nothing else in
the file changes (in-editor edits are kept).

    python tools/hide_secrets.py
"""
import json
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")

# level -> the hat hidden in its bonus room
SECRETS = {"w1_3": "banana", "w2_2": "duck", "w5_3": "cone", "w6_3": "fishbowl", "w8_3": "mini_ufo"}


def main():
    for key, hat in SECRETS.items():
        path = os.path.join(ROOT, "levels", key + ".json")
        text = open(path, encoding="utf-8").read()
        d = json.loads(text)
        if any(e.get("type") == "secret_hat" for e in d["entities"]):
            print(f"{key}: already has its secret")
            continue
        room = next((e for e in d["entities"] if e.get("type") == "room"), None)
        if room is None:
            print(f"{key}: no bonus room")
            continue
        x, y = int(room["x"]) + int(room.get("w", 24)) - 4, int(room["y"]) - 5   # far end of the room, on its floor
        if d["tiles"][y][x] not in ".o" or d["tiles"][y + 1][x] not in "#%=":
            print(f"{key}: no floor at {x},{y}")
            continue
        entry = {"type": "secret_hat", "x": x, "y": y, "hat": hat}
        # insert as one more line in the file's own layout (one entity per line)
        i = text.rindex("}", 0, text.rindex("]"))
        text = text[:i + 1] + ",\n    " + json.dumps(entry) + text[i + 1:]
        json.loads(text)  # still valid
        open(path, "w", encoding="utf-8").write(text)
        print(f"{key}: hid the {hat} at {x},{y}")


if __name__ == "__main__":
    main()
