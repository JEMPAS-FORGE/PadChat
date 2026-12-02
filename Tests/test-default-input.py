"""Exercise the capture-time input resolver across simulated Windows boots without opening audio."""
from pathlib import Path
import json
import runpy
import tempfile

root = Path(__file__).resolve().parents[1]

class Devices:
    def __init__(self, default):
        self.default = default

    def query_hostapis(self):
        return [{"name": "MME", "default_input_device": self.default}, {"name": "WASAPI"}]

    def query_devices(self):
        return [{"name": name, "hostapi": host, "max_input_channels": inputs} for name, host, inputs in
                [("Microsoft Sound Mapper - Input", 0, 1), ("USB headset", 0, 1), ("Laptop", 0, 1),
                 ("Speakers", 0, 0), ("Other API", 1, 1)]]

mic = runpy.run_path(str(root / "Helper" / "microphone_inputs.py"))
with tempfile.TemporaryDirectory(dir=root / "Tests") as directory:
    config = Path(directory) / "voice-microphone.json"
    def choose(default):
        return mic["resolve_selection"](mic["input_devices"](Devices(default)), mic["read_selection"](config))
    for index in (0, 1, 2):
        assert choose(index) == index
    config.write_text(json.dumps(mic["DEFAULT_INPUT"]))
    assert choose(1) == 1 and choose(2) == 2
    for invalid in (-1, 3, 4, 99):
        try:
            choose(invalid)
        except ValueError:
            pass
        else:
            raise AssertionError("Missing Windows default must not select another device")
    config.write_text(json.dumps({"name": "USB headset", "hostapi": "MME"}))
    assert choose(2) == 1
    for bad in ("unreadable", json.dumps({"name": "Missing headset", "hostapi": "MME"})):
        config.write_text(bad)
        try:
            choose(2)
        except ValueError:
            pass
        else:
            raise AssertionError("A broken or missing pinned input must not fall back")
print("Shipping worker passed default, restart, mapper, pin, missing and invalid input checks.")
