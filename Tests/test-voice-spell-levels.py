"""Use the production capture loop with deterministic buffers. No live device or model."""
import ast
import json
import math
import queue
import sys
import threading
from pathlib import Path
from types import SimpleNamespace
import numpy as np


def exercise(path):
    source = path.read_text(encoding='utf-8-sig')
    tree = ast.parse(source, str(path))
    tree.body = [node for node in tree.body if isinstance(node, ast.FunctionDef) and node.name == 'main']
    events, callbacks, recorded, expected = [], [], [], []
    now = 50.0

    class Stream:
        def __init__(self, callback, **kwargs):
            callbacks.append(callback)
        def start(self): pass
        def stop(self): pass
        def close(self): pass

    class Jobs:
        condition = threading.Condition()
        pending = None
        running = False
        def __init__(self, *args): pass
        def cancel(self): pass
        def close(self): pass
        def submit(self, kind, sid, audio):
            if kind == 'result':
                recorded.append((sid, audio.copy()))
            return True

    def feed(level, which=-1):
        rms = 10 ** ((.55*level-65)/20) if level else 0
        block = np.full((160, 1), rms, dtype=np.float32)
        callbacks[which](block, len(block), None, None)
        if which == -1 and len(callbacks) == 2:
            expected.extend(block[:, 0])

    def actions():
        yield {'cmd':'start','id':31}
        feed(75)
        yield None
        yield {'cmd':'cancel'}
        yield {'cmd':'start','id':32}
        feed(100, 0)  # late callback for a cancelled recording
        yield None
        for v in (0,23,47,84):
            for j in range(4):
                feed(v)
                feed(0)  # a brief syllable preceding a silent block must survive
                yield None
        for _ in range(8):
            yield None  # a stall must never renew the last loud reading
        feed(0)
        yield None
        yield {'cmd':'stop','id':32}
        feed(100, 0)
        yield {'cmd':'quit'}

    steps = actions()

    class Commands:
        def get(self, timeout):
            nonlocal now
            now += timeout
            cmd = next(steps)
            if cmd is None: raise queue.Empty
            return cmd

    mocks = dict(queue=SimpleNamespace(Queue=Commands,Empty=queue.Empty),
        sys=SimpleNamespace(argv=['test']), np=np, math=math,
        load_model=lambda **kw: None, RecognitionJobs=Jobs, time=SimpleNamespace(monotonic=lambda:now),
        threading=SimpleNamespace(Thread=lambda **kw:SimpleNamespace(start=lambda:None), Lock=threading.Lock),
        sd=SimpleNamespace(InputStream=Stream),resolve_selection=lambda *_:0,
        input_devices=lambda *_:[],read_selection=lambda:None,
        emit=lambda kind,**kw: events.append((round(now,3),kind,kw)))
    exec(compile(tree, str(path), 'exec'), mocks)
    mocks['main']()
    assert not any(k=='error' for _,k,_ in events), events
    levels=[(t,k['level']) for t,kind,k in events if kind=='level' and k['id']==32]
    assert [v for _,v in levels]==[0]*4+[23]*4+[47]*4+[84]*4+[0],levels
    assert max(b[0]-a[0] for a,b in zip(levels[:15],levels[1:16])) < .051
    assert len(recorded)==1 and recorded[0][0]==32
    np.testing.assert_array_equal(recorded[0][1], expected)
    print('PASS',path.name,'20 Hz active, callback peaks, silent frames, stall, cancel, restart, exact',len(expected),'samples retained')
    return levels

if __name__ == '__main__':
    exercise(Path(sys.argv[1]) if len(sys.argv)>1 else Path(__file__).resolve().parents[1]/'Helper'/'voice_worker.py')

