# demo.s - ZedBoard demo program for the Design_2 single-cycle RISC-V
# Reads n = SW4..SW0, computes fib(0..n), keeps the table in data memory,
# loads fib(n) back and shows its low 8 bits on the LEDs (LED view 00).
# Then waits about 0.25 s (at 50 MHz) and starts again, so changing the
# switches changes the LEDs. Uses ALU ops, branches, JAL, LW, SW and LUI.
        lui  s0, 0x80000          # s0 = 0x8000_0000 = IO base
main:   lw   t0, 4(s0)            # t0 = switches
        andi t0, t0, 31           # n = SW4..SW0
        addi t1, x0, 0            # a = fib(0)
        addi t2, x0, 1            # b = fib(1)
        addi t3, x0, 0            # i = 0
        addi t4, x0, 0            # pointer into data memory
loop:   bge  t3, t0, done         # while i < n
        sw   t1, 0(t4)            #   dmem[i] = fib(i)
        add  t5, t1, t2           #   next = a + b
        mv   t1, t2               #   a = b
        mv   t2, t5               #   b = next
        addi t3, t3, 1            #   i++
        addi t4, t4, 4
        j    loop
done:   sw   t1, 0(t4)            # dmem[n] = fib(n)
        lw   a0, 0(t4)            # load it back (exercise the load path)
        sw   a0, 0(s0)            # LEDs = fib(n)
        li   a1, 6000000          # delay: 2 cycles per turn, about 0.25 s at 50 MHz
wait:   addi a1, a1, -1
        bne  a1, x0, wait
        j    main
