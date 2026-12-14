"""Offline build tool only. Inputs and rendered audio stay outside source control."""
import hashlib
import json
import plistlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WORK = ROOT / '.build/heart'
SOURCE = WORK / 'source'
BANK = WORK / 'Heart.bank'
INPUTS = {
    'model.onnx': '8fbea51ea711f2af382e88c833d9e288c6dc82ce5e98421ea61c058ce21a34cb',
    'af_heart.bin': 'd583ccff3cdca2f7fae535cb998ac07e9fcb90f09737b9a41fa2734ec44a8f0b',
    'tokenizer.json': '77a02c8e164413299b4b4c403b14f8e0e1c1b727db4d46a09d6327b861060a34',
}

# US phonemes in Kokoro's vocabulary. Each duration is a complete sentence.
SMALL = ('_ wˈʌn tˈu θɹˈi fˈɔɹ fˈIv sˈɪks sˈɛvən ˈAt nˈIn tˈɛn ɪlˈɛvən twˈɛlv '
         'θɜɹtˈin fɔɹtˈin fɪftˈin sɪkstˈin sɛvəntˈin Atˈin nIntˈin').split()
TENS = '_ _ twˈɛnti θˈɜɹɾi fˈɔɹɾi fˈɪfti sˈɪksti sˈɛvənti ˈAɾi nˈInti'.split()


def number(n):
    if n < 20:
        return SMALL[n]
    unit = 100 if n >= 100 else 10
    base = 'wˈʌn hˈʌndɹəd' if unit == 100 else TENS[n // 10]
    return base + (' ' + number(n % unit) if n % unit else '')


def manifest():
    lines = json.loads(Path(__file__).with_name('phrases.json').read_text())
    if len(lines) != 37 or any(not k or not v for k, v in lines.items()):
        raise ValueError('Expected 37 fixed Heart phrases')
    for n in range(1, 181):
        if n <= 30:
            lines[str(n)] = number(n)
        duration = f'{n} second' + ('s' if n != 1 else '')
        spoken = number(n) + ' sˈɛkənd' + ('z' if n != 1 else '')
        lines['Rest extended by ' + duration] = 'ɹˈɛst ɪkstˈɛndɪd bI ' + spoken
        if n == 1 or n % 15 == 0:
            lines['Rest for ' + duration] = 'ɹˈɛst fɔɹ ' + spoken
    if len(lines) != 260:
        raise ValueError('Expected 260 unique Heart segments')
    return lines


def render():
    import numpy as np
    import onnxruntime as rt

    for name, digest in INPUTS.items():
        if hashlib.sha256((SOURCE / name).read_bytes()).hexdigest() != digest:
            raise ValueError(f'Unexpected {name}')
    rt.disable_telemetry_events()
    opts = rt.SessionOptions()
    opts.intra_op_num_threads = 4
    model = rt.InferenceSession(str(SOURCE / 'model.onnx'), opts,
                                providers=['CPUExecutionProvider'])
    vocab = json.loads((SOURCE / 'tokenizer.json').read_text())['model']['vocab']
    style = np.fromfile(SOURCE / 'af_heart.bin', '<f4').reshape(-1, 256)
    bank = {}
    for text, phones in manifest().items():
        p = phones + '.'
        x = model.run(None, dict(input_ids=np.array([[0, *[vocab[c] for c in p], 0]]),
                                 style=style[len(p):len(p)+1],
                                 speed=np.array([1.0], np.float32)))[0].flatten()
        active = np.flatnonzero(abs(x) > .005)
        x = x[max(0, active[0]-720):active[-1]+1200]
        if not np.isfinite(x).all() or not 2400 < len(x) < 240000:
            raise ValueError(f'Invalid audio for {text}')
        x[:120] *= np.linspace(0, 1, 120)
        x[-120:] *= np.linspace(1, 0, 120)
        x *= min(.87/max(abs(x)), .11/np.sqrt(np.mean(x*x)))
        bank[text] = np.round(x * 32767).astype('<i2').tobytes()
        if len(bank) % 25 == 0:
            print(len(bank), flush=True)
    # Atomic replacement keeps a previous working bank if a render fails.
    temp = BANK.with_suffix('.tmp')
    temp.write_bytes(plistlib.dumps(bank, fmt=plistlib.FMT_BINARY))
    temp.replace(BANK)
    print(len(bank), 'segments,', BANK.stat().st_size, 'bytes')


if __name__ == '__main__':
    render()
