# TURN and network test plan

TURN credentials are supplied only at build/runtime via TURN_URL, TURN_USERNAME and TURN_CREDENTIAL. Never commit a TURN shared secret.

## Required matrix
- Wi-Fi to Wi-Fi, same LAN.
- Wi-Fi to mobile LTE/5G.
- Mobile data to mobile data, different carriers.
- Symmetric NAT / CGNAT on both endpoints (force TURN relay).
- UDP blocked: test TURN over TCP and TLS (typically 443).
- Background/foreground transitions, permission denial, network handover.
- Audio-only and camera video; verify ICE restart and call timeout.

## Acceptance criteria
- Incoming call appears for callee and can be accepted/rejected.
- Caller receives answer/reject/hangup signals.
- When relay is forced, selected ICE candidate pair is relay.
- No call is marked connected until remote media/ICE connection is established.
- Ended/rejected/missed calls release tracks, peer connection and realtime channel.

A real TURN test requires valid TURN credentials and two physical devices on independent networks. CI compilation cannot prove real-world NAT traversal.
