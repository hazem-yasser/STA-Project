// bar_func.vh - turn the power accumulator into a thermometer bar (0..8 LEDs)
// LED j lights when the highest set bit of acc is at position >= 11 + j.
function [7:0] bar(input [31:0] a);
    integer i, j;
    reg [5:0] p;
    begin
        p = 6'd0;
        for (i = 0; i < 32; i = i + 1)
            if (a[i]) p = i;
        bar = 8'd0;
        for (j = 0; j < 8; j = j + 1)
            if (a != 32'd0 && p >= 11 + j) bar[j] = 1'b1;
    end
endfunction
