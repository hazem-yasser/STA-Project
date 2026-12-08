// tb_fir_golden.v - self-checking FIR testbench for CI (iverilog + vvp)
// Works for BOTH fir8 versions; only the latency differs:
//   rtl/v1/fir8.v : LAT = 2   (input tap register + output register)
//   rtl/v2/fir8.v : LAT = 5   (3 extra pipeline stages)
// y_out after clock edge n must equal  sum_k c[mode(n-LAT+1)][k] * x(n-LAT+1-k) / 64  (x, mode = inputs seen at each edge)
// Prints "PASS" or calls $fatal (non-zero exit) on the first mismatch.
`timescale 1ns/1ps
module tb_fir_golden;
    parameter LAT = 2;
    parameter N   = 3000;

    reg clk = 0, rst = 1;
    reg [2:0] noise = 3'd5;
    reg [1:0] mode  = 2'd0;
    wire signed [7:0]  sample;
    wire signed [12:0] y;

    always #2.5 clk = ~clk;

    sig_gen u_gen (.clk(clk), .rst(rst), .noise_lvl(noise), .sample(sample));
    fir8    u_fir (.clk(clk), .rst(rst), .mode(mode), .x_in(sample), .y_out(y));

    // golden coefficients (same table as the RTL)
    function signed [7:0] c(input [1:0] m, input integer k);
        case (m)
            2'd1: case (k) 0,7: c = 2;  1,6: c = 6;  2,5: c = 10; default: c = 14; endcase
            2'd2: case (k) 0: c = -4; 1: c = -8; 2: c = -12; 3: c = 48;
                           4: c = -12; 5: c = -8; 6: c = -4; default: c = 0; endcase
            default: c = (k == 0) ? 8'sd64 : 8'sd0;
        endcase
    endfunction

    // history of what was on the inputs at each edge
    reg signed [7:0] xh [0:N+16];
    reg        [1:0] mh [0:N+16];
    integer n, k, errors, checked, last_switch;
    reg signed [18:0] acc;
    reg signed [12:0] exp_y;

    initial begin
        errors = 0; checked = 0; last_switch = 0;
        repeat (4) @(posedge clk);
        #1 rst = 0;
        for (n = 0; n < N; n = n + 1) begin
            if (n == 1000) begin mode = 2'd1; last_switch = n; end
            if (n == 2000) begin mode = 2'd2; last_switch = n; end
            xh[n] = sample;              // value sampled by this edge
            mh[n] = mode;
            @(posedge clk);
            #0.1;
            if (n >= LAT + 8 && n - LAT >= last_switch + 1) begin
                acc = 0;
                for (k = 0; k < 8; k = k + 1)
                    acc = acc + xh[n - LAT + 1 - k] * c(mh[n - LAT + 1], k);
                exp_y = acc[18:6];
                checked = checked + 1;
                if (y !== exp_y) begin
                    errors = errors + 1;
                    if (errors < 5)
                        $display("MISMATCH n=%0d mode=%0d y=%0d expected=%0d", n, mh[n-LAT+1], y, exp_y);
                end
            end
        end
        $display("fir8 LAT=%0d: checked %0d cycles, %0d errors", LAT, checked, errors);
        if (errors != 0 || checked < 2500) $fatal(1, "FAIL");
        $display("PASS");
        $finish;
    end
endmodule
