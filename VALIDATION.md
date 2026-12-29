# Beta validation

Target WoW Forever 1.60.1.71619, interface 16001. The tests use isolated fixtures and bundled synthetic samples. They do not establish live compatibility. Verify installation and repair on a second PC, real controller chords, combat, whisper delivery, field focus and voice before promoting a stable release.

Checks cover temporary bindings, controller disconnects, whispers, recipes, bag allocations, auction quotes, transaction history and installer version handling. Simulated controller input and recorded speech samples cannot verify controller timing, server responses or microphone hardware.

Beta 3 adds checks for native chat focus, recipient selection, delayed voice delivery and how Reload UI handles a popup during and outside combat. A protected action can still interrupt controller input. The cause of all live lockups has not been established.
