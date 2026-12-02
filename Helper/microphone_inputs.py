"""Follow the Windows recording default or resolve a pinned MME endpoint."""
import json
import os
from pathlib import Path

SETTINGS = Path(os.environ.get('PADCHAT_DATA_DIR', str(Path(os.environ.get('LOCALAPPDATA', str(Path.home()))) / 'PadChat'))) / 'voice-microphone.json'

DEFAULT_INPUT = {'name': 'Windows default microphone', 'hostapi': 'WindowsDefault'}


def input_devices(sd):
    # MME permits the existing 16 kHz mono capture and avoids listing each
    # Windows endpoint repeatedly through DirectSound, WASAPI and WDM-KS.
    apis = sd.query_hostapis()
    devices = sd.query_devices()
    # PortAudio's MME default can be the Windows Sound Mapper. Keep its
    # actual index, including zero, and never substitute the first headset.
    default_index = next((api.get('default_input_device', -1) for api in apis if api['name'] == 'MME'), -1)
    choices = []
    if 0 <= default_index < len(devices):
        device = devices[default_index]
        if device['max_input_channels'] > 0 and apis[device['hostapi']]['name'] == 'MME':
            choices.append(dict(DEFAULT_INPUT, index=default_index))
    return choices + [dict(index=i, name=d['name'], hostapi=apis[d['hostapi']]['name'])
            for i, d in enumerate(devices)
            if d['max_input_channels'] > 0
            and apis[d['hostapi']]['name'] == 'MME'
            and d['name'] != 'Microsoft Sound Mapper - Input']

def read_selection(path=SETTINGS):
    try:
        value = json.loads(Path(path).read_text(encoding='utf-8-sig'))
        if value == DEFAULT_INPUT:
            return DEFAULT_INPUT.copy()
        if isinstance(value, dict) and isinstance(value.get('name'), str) and value.get('hostapi') == 'MME':
            return value
    except FileNotFoundError:
        return DEFAULT_INPUT.copy()
    except (OSError, ValueError):
        pass
    return None

def resolve_selection(devices, selected):
    if not selected:
        raise ValueError('Choose a microphone in /padchat voice, then Save & reload UI.')
    matches = [d for d in devices
               if d['name'] == selected['name'] and d['hostapi'] == selected['hostapi']]
    if not matches and selected == DEFAULT_INPUT:
        raise ValueError('Windows has no default recording input available. Check Windows Sound settings and try again.')
    if len(matches) != 1:
        raise ValueError('Your selected microphone is unavailable or ambiguous. Choose a microphone again.')
    return matches[0]['index']
