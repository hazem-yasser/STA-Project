// tb_top_smoke.v - whole-design smoke test for CI (any RTL version)
// Checks: reset works, the LED bar leaves 0 and has no X/Z once the
// signal is running, and the filter output is never X after warm-up.
`timescale 1ns/1ps
module tb_top_smoke;
    reg        clk_100 = 0;
    reg        btn_rst = 0;
    reg  [7:0] sw      = 8'b000_101_01;   // noise 5, smooth filter
    wire [7:0] led;
    integer i, lit;

    always #5 clk_100 = ~clk_100;

    top dut (.clk_100(clk_100), .btn_rst(btn_rst), .sw(sw), .led(led));

    initial begin
        #1 btn_rst = 1;               // press reset (a real 0->1 edge)
        repeat (40) @(posedge clk_100);
        if (led !== 8'd0) $fatal(1, "FAIL: LEDs not cleared by reset (%b)", led);
        btn_rst = 0;
        lit = 0;
        for (i = 0; i < 20000; i = i + 1) begin
            @(posedge clk_100);
            if (i > 200 && ^dut.y === 1'bx) $fatal(1, "FAIL: filter output X at cycle %0d", i);
            if (i > 2000 && ^led === 1'bx)   $fatal(1, "FAIL: LED X/Z at cycle %0d", i);
            if (led != 8'd0) lit = lit + 1;
        end
        if (lit == 0) $fatal(1, "FAIL: LED bar never lit");
        // bar must be a thermometer code (no gaps)
        if (((led + 8'd1) & led) != 8'd0) $fatal(1, "FAIL: LED pattern %b is not a bar", led);
        $display("top smoke: LEDs lit in %0d of 20000 cycles, final bar %b", lit, led);
        $display("PASS");
        $finish;
    end
endmodule
