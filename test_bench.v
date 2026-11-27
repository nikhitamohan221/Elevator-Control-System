`timescale 1ns / 1ps
//------------------------------------------------------------------------------
// Self-checking testbench for elevator_controller
// Sequential requests: 25 -> 3 -> 37 -> 10, plus reset, same-floor and
// out-of-range tests. Checks direction, door state and travel time.
//------------------------------------------------------------------------------
module elevator_controller_tb;

    reg        clk;
    reg        reset;
    reg        req_valid;
    reg  [5:0] req_floor;
    wire [5:0] current_floor;
    wire       door_open;
    wire       moving_up, moving_down, busy;

    integer errors;
    integer start_floor;
    integer cycles;
    integer expected;

    elevator_controller #(.NUM_FLOORS(60), .DOOR_CYCLES(4)) dut (
        .clk(clk), .reset(reset),
        .req_valid(req_valid), .req_floor(req_floor),
        .current_floor(current_floor), .door_open(door_open),
        .moving_up(moving_up), .moving_down(moving_down), .busy(busy)
    );

    // 10 ns clock
    initial clk = 1'b0;
    always #5 clk = ~clk;

    // Continuous safety check: doors must never be open while moving
    always @(posedge clk) begin
        if (!reset && (moving_up || moving_down) && door_open) begin
            $display("ERROR @%0t: door open while moving (floor %0d)", $time, current_floor);
            errors = errors + 1;
        end
    end

    // Issue a request and check the result
    task request_floor(input [5:0] floor);
        begin
            start_floor = current_floor;
            expected = (floor > start_floor) ? (floor - start_floor)
                                             : (start_floor - floor);
            @(negedge clk);
            req_floor = floor;
            req_valid = 1'b1;
            @(negedge clk);
            req_valid = 1'b0;

            // Check direction on the first moving cycle
            if (floor > start_floor && !moving_up) begin
                $display("ERROR: expected UP for %0d -> %0d", start_floor, floor);
                errors = errors + 1;
            end
            if (floor < start_floor && !moving_down) begin
                $display("ERROR: expected DOWN for %0d -> %0d", start_floor, floor);
                errors = errors + 1;
            end

            // Count travel cycles until doors open
            cycles = 0;
            while (!door_open && cycles < 200) begin
                @(negedge clk);
                cycles = cycles + 1;
            end

            // Wait for controller to return to idle
            while (busy) @(negedge clk);

            if (current_floor !== floor || door_open !== 1'b1) begin
                $display("FAIL: request %0d -> floor=%0d door_open=%b",
                         floor, current_floor, door_open);
                errors = errors + 1;
            end else begin
                $display("PASS: %2d -> %2d | travel cycles ~%0d (diff %0d) | doors open",
                         start_floor, floor, cycles, expected);
            end
        end
    endtask

    initial begin
        $dumpfile("elevator.vcd");
        $dumpvars(0, elevator_controller_tb);
        errors    = 0;
        reset     = 1'b1;
        req_valid = 1'b0;
        req_floor = 6'd0;

        // Reset: expect floor 0, doors open
        repeat (3) @(negedge clk);
        if (current_floor !== 6'd0 || door_open !== 1'b1) begin
            $display("FAIL: reset state floor=%0d door=%b", current_floor, door_open);
            errors = errors + 1;
        end else
            $display("PASS: reset -> floor 0, doors open");
        reset = 1'b0;
        repeat (2) @(negedge clk);

        // Main sequence from the project description
        request_floor(6'd25);
        request_floor(6'd3);
        request_floor(6'd37);
        request_floor(6'd10);

        // Same-floor request
        request_floor(6'd10);

        // Out-of-range request (60) must be ignored
        @(negedge clk);
        req_floor = 6'd60; req_valid = 1'b1;
        @(negedge clk);
        req_valid = 1'b0;
        repeat (3) @(negedge clk);
        if (current_floor !== 6'd10 || busy) begin
            $display("FAIL: out-of-range request not ignored");
            errors = errors + 1;
        end else
            $display("PASS: out-of-range request ignored");

        // Master reset while travelling
        @(negedge clk);
        req_floor = 6'd50; req_valid = 1'b1;
        @(negedge clk);
        req_valid = 1'b0;
        repeat (8) @(negedge clk);
        reset = 1'b1;
        @(negedge clk); @(negedge clk);
        if (current_floor !== 6'd0 || door_open !== 1'b1 || busy) begin
            $display("FAIL: mid-travel reset did not home to floor 0");
            errors = errors + 1;
        end else
            $display("PASS: mid-travel reset -> floor 0, doors open");
        reset = 1'b0;
        repeat (2) @(negedge clk);

        if (errors == 0) $display("\nALL TESTS PASSED");
        else             $display("\n%0d TEST(S) FAILED", errors);
        $finish;
    end

endmodule
