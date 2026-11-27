`timescale 1ns / 1ps
//------------------------------------------------------------------------------
// 60-Floor Elevator Controller
//  - Positive-edge clocked sequential logic
//  - Global synchronous master reset: homes to floor 0 and opens the doors
//  - Difference tracking (requested - current) decides direction and arrival
//  - Floors 0..59; requests outside this range are ignored
//------------------------------------------------------------------------------
module elevator_controller #(
    parameter NUM_FLOORS = 60,
    parameter DOOR_CYCLES = 4          // clock cycles doors stay open on arrival
)(
    input  wire       clk,
    input  wire       reset,           // master reset (active high)
    input  wire       req_valid,       // pulse high to request a floor
    input  wire [5:0] req_floor,       // requested floor (0..59)
    output reg  [5:0] current_floor,
    output reg        door_open,
    output wire       moving_up,
    output wire       moving_down,
    output wire       busy             // high while moving or doors cycling
);

    // State encoding
    localparam [1:0] IDLE  = 2'd0,
                     UP    = 2'd1,
                     DOWN  = 2'd2,
                     DOORS = 2'd3;

    reg [1:0] state;
    reg [5:0] target_floor;
    reg [3:0] door_timer;

    // Difference between requested (target) and current floor, signed
    wire signed [6:0] diff = $signed({1'b0, target_floor}) -
                             $signed({1'b0, current_floor});

    assign moving_up   = (state == UP);
    assign moving_down = (state == DOWN);
    assign busy        = (state != IDLE);

    always @(posedge clk) begin
        if (reset) begin
            // Safe-state protocol: home to floor 0, doors open
            state         <= IDLE;
            current_floor <= 6'd0;
            target_floor  <= 6'd0;
            door_open     <= 1'b1;
            door_timer    <= 4'd0;
        end else begin
            case (state)
                IDLE: begin
                    if (req_valid && req_floor < NUM_FLOORS) begin
                        target_floor <= req_floor;
                        if (req_floor == current_floor) begin
                            // Already here: keep doors open for a cycle
                            door_open  <= 1'b1;
                            door_timer <= 4'd0;
                            state      <= DOORS;
                        end else begin
                            door_open <= 1'b0;   // close doors before moving
                            state     <= (req_floor > current_floor) ? UP : DOWN;
                        end
                    end
                end

                UP: begin
                    current_floor <= current_floor + 6'd1;
                    if (diff == 7'sd1) begin      // arrives this clock
                        door_open  <= 1'b1;
                        door_timer <= 4'd0;
                        state      <= DOORS;
                    end
                end

                DOWN: begin
                    current_floor <= current_floor - 6'd1;
                    if (diff == -7'sd1) begin     // arrives this clock
                        door_open  <= 1'b1;
                        door_timer <= 4'd0;
                        state      <= DOORS;
                    end
                end

                DOORS: begin
                    door_open <= 1'b1;
                    if (door_timer == DOOR_CYCLES - 1)
                        state <= IDLE;            // doors stay open while idle
                    else
                        door_timer <= door_timer + 4'd1;
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule
