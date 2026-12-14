"""Verify or restore a local bank. Only Python's standard library is needed."""
import hashlib
import plistlib
import sys
from pathlib import Path

from render import BANK, manifest


def verify(data):
    clips = plistlib.loads(data)
    keys = set(manifest())
    if set(clips) != keys:
        raise ValueError(f'Unexpected or missing prompt keys: {keys ^ set(clips)}')
    for text, pcm in clips.items():
        if (not isinstance(pcm, bytes) or not 4800 <= len(pcm) <= 480000
                or len(pcm) % 2 or not any(pcm)):
            raise ValueError(f'Invalid audio for {text}')
    print(len(clips), 'segments, SHA-256', hashlib.sha256(data).hexdigest())


if __name__ == '__main__':
    source = Path(sys.argv[1]) if len(sys.argv) == 2 else BANK
    data = source.read_bytes()
    verify(data)
    if source.resolve() != BANK.resolve():
        BANK.parent.mkdir(parents=True, exist_ok=True)
        temp = BANK.with_suffix('.staging')
        temp.write_bytes(data)
        temp.replace(BANK)
    print(BANK)
