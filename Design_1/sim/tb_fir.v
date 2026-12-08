// tb_fir.v - drives fir8 (v1 or v2, whichever is compiled) with the real
// sig_gen output in all 3 filter modes and dumps y_out every cycle.
// run_sim.sh compiles it twice and checks: y_v2[n] == y_v1[n-3].
`timescale 1ns/1ps
module tb_fir;
    reg clk = 0, rst = 1;
    reg [2:0] noise = 3'd5;
    reg [1:0] mode  = 2'd0;
    wire signed [7:0]  sample;
    wire signed [12:0] y;
    integer fd, n;

    always #2.5 clk = ~clk;   // 200 MHz

    sig_gen u_gen (.clk(clk), .rst(rst), .noise_lvl(noise), .sample(sample));
    fir8    u_fir (.clk(clk), .rst(rst), .mode(mode), .x_in(sample), .y_out(y));

    initial begin
        fd = $fopen("y_out.txt", "w");
        repeat (4) @(posedge clk);
        rst = 0;
        for (n = 0; n < 3000; n = n + 1) begin
            if (n == 1000) mode = 2'd1;   // smooth
            if (n == 2000) mode = 2'd2;   // sharp
            @(posedge clk);
            #0.1 $fwrite(fd, "%0d %0d %0d\n", n, sample, y);
        end
        $fclose(fd);
        $finish;
    end
endmodule
