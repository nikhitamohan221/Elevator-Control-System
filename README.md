# Elevator-Control-System
A Verilog-based synchronous elevator controller that manages vertical transit, motor direction, and door states for a 60-floor building with an integrated master reset safety protocol

## Features
- Positive-edge clock-triggered sequential logic (FSM: `IDLE`, `UP`, `DOWN`, `DOORS`)
- Global master reset override: homes to floor 0 and opens the doors (safe-state protocol)
- Difference tracking between requested and current floor to decide direction and detect arrival
- Doors close before movement and stay open on arrival
- Out-of-range requests (>= 60) are ignored

## Files
| File | Description |
|------|-------------|
| `elevator_controller.v` | Elevator controller RTL |
| `elevator_controller_tb.v` | Self-checking testbench |

## Testbench coverage
- Reset state: floor 0, doors open
- Sequential requests: **25 -> 3 -> 37 -> 10**, checking direction, travel time and door state
- Same-floor request
- Out-of-range request (floor 60) ignored
- Master reset asserted mid-travel
- Continuous check that doors are never open while moving

## Run (Icarus Verilog)
```bash
iverilog -g2012 -o sim elevator_controller.v elevator_controller_tb.v
vvp sim
gtkwave elevator.vcd   # optional waveform view
```

Expected output ends with `ALL TESTS PASSED`.

## Ports
| Port | Dir | Description |
|------|-----|-------------|
| `clk` | in | Clock |
| `reset` | in | Master reset (active high) |
| `req_valid` | in | Pulse to request a floor |
| `req_floor[5:0]` | in | Requested floor |
| `current_floor[5:0]` | out | Current floor |
| `door_open` | out | Door state |
| `moving_up` / `moving_down` | out | Direction |
| `busy` | out | High while moving or doors cycling |
