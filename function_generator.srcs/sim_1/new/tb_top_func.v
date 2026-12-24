`timescale 1ns / 1ps
//  Test 1: 4 dang song  - ftw = 2^24 => dung 256 mau/chu ky, kiem tra tung mau
//  Test 2: tan so       - do chu ky wave_sqr, so voi 2^32 / ftw
//  Test 3: bo MUX       - dac_data phai bang song duoc chon, tre dung 1 clock
//  Test 4: reset        - reset giua chung thi phase ve 0
module tb_top_func;

    reg         clk = 1'b0;
    reg         rst = 1'b1;
    reg  [1:0]  sel = 2'b00;
    reg  [31:0] ftw = 32'd0;

    wire [11:0] sin, sqr, w_tri, saw, dac_data;

    integer errors = 0;

    dds_core dut (
        .clk (clk),
        .rst (rst),
        .sel (sel),
        .ftw (ftw),
        .sin (sin),
        .sqr (sqr),
        .w_tri (w_tri),
        .saw (saw),
        .dac_data (dac_data)
    );

    always #5 clk = ~clk;

    // Chan treo mo phong (neu thiet ke bi ket thi bao loi thay vi chay mai)
    initial begin
        #500000;
        $display("LOI: qua thoi gian (timeout), kiem tra lai thiet ke/testbench");
        $finish;
    end
    // Giu rst = 1 trong 3 clock roi nha. Luc tra ve, phase_acc = 0.
    task apply_reset;
        begin
            @(negedge clk);
            rst = 1'b1;
            repeat (3) @(negedge clk);
            rst = 1'b0;
        end
    endtask

    // ---------------- Test 1: 4 dang song ----------------
    reg [11:0] sin_mem [0:255];

    task test_waveforms;
        integer n;
        reg [11:0] e_saw, e_sqr, e_tri;
        reg [11:0] s_min, s_max;
        integer    t1_err;
        begin
            $display("--- Test 1: 4 dang song (ftw = 2^24 => 256 mau/chu ky) ---");
            t1_err = 0;
            ftw = 32'h0100_0000;
            apply_reset;                    // phase_acc = 0 tai thoi diem nay

            for (n = 0; n < 256; n = n + 1) begin
                // Tai mau thu n: phase_acc = n << 24
                e_saw = n * 16;
                e_sqr = (n < 128) ? 12'd4095 : 12'd0;
                e_tri = (n < 128) ? (n * 32) : (~((n - 128) * 32));

                if (saw !== e_saw) begin
                    t1_err = t1_err + 1;
                    $display("  LOI saw mau %0d: duoc %0d, ky vong %0d", n, saw, e_saw);
                end
                if (sqr !== e_sqr) begin
                    t1_err = t1_err + 1;
                    $display("  LOI sqr mau %0d: duoc %0d, ky vong %0d", n, sqr, e_sqr);
                end
                if (w_tri !== e_tri) begin
                    t1_err = t1_err + 1;
                    $display("  LOI tri mau %0d: duoc %0d, ky vong %0d", n, w_tri, e_tri);
                end
                sin_mem[n] = sin;
                @(negedge clk);
            end

            // Song sin: kiem tra theo tinh chat (khong can bang tham chieu)
            s_min = 12'hFFF;
            s_max = 12'd0;
            for (n = 0; n < 256; n = n + 1) begin
                if (sin_mem[n] < s_min) s_min = sin_mem[n];
                if (sin_mem[n] > s_max) s_max = sin_mem[n];
            end
            if (s_min !== 12'd0 || s_max !== 12'd4095) begin
                t1_err = t1_err + 1;
                $display("  LOI sin: min/max = %0d/%0d, ky vong 0/4095", s_min, s_max);
            end
            for (n = 0; n < 128; n = n + 1) begin
                // Doi xung nua chu ky: sin(x + 180 do) = 4095 - sin(x)
                if (sin_mem[n] + sin_mem[n + 128] !== 12'd4095) begin
                    t1_err = t1_err + 1;
                    $display("  LOI sin doi xung nua chu ky tai mau %0d", n);
                end
                // Guong qua dinh: sin(x) = sin(180 do - x)
                if (sin_mem[n] !== sin_mem[127 - n]) begin
                    t1_err = t1_err + 1;
                    $display("  LOI sin guong qua dinh tai mau %0d", n);
                end
            end
            for (n = 0; n < 63; n = n + 1) begin
                // Phan tu thu nhat phai tang ngat
                if (!(sin_mem[n] < sin_mem[n + 1])) begin
                    t1_err = t1_err + 1;
                    $display("  LOI sin khong tang o mau %0d -> %0d", n, n + 1);
                end
            end

            errors = errors + t1_err;
            if (t1_err == 0) $display("  Test 1 DAT");
            else             $display("  Test 1 CO %0d LOI", t1_err);
        end
    endtask

    // ---------------- Test 2: tan so ----------------
    // Do so clock giua 2 canh len lien tiep cua wave_sqr.
    task measure_period;
        input [31:0] f;
        input integer expected;
        input integer tol;
        integer cnt;
        begin
            ftw = f;
            apply_reset;
            while (sqr !== 12'd0)    @(negedge clk);   // cho song vuong xuong 0
            while (sqr !== 12'd4095) @(negedge clk);   // canh len thu nhat
            cnt = 0;
            while (sqr !== 12'd0)    begin @(negedge clk); cnt = cnt + 1; end
            while (sqr !== 12'd4095) begin @(negedge clk); cnt = cnt + 1; end

            if (cnt < expected - tol || cnt > expected + tol) begin
                errors = errors + 1;
                $display("  LOI ftw=%0d: chu ky %0d clk, ky vong %0d (+-%0d)", f, cnt, expected, tol);
            end else begin
                $display("  ftw=%0d: chu ky %0d clk (ky vong %0d) DAT", f, cnt, expected);
            end
        end
    endtask

    // ---------------- Test 3: MUX ----------------
    // Mo hinh tham chieu: lay song duoc chon tai canh len, giong het DUT.
    reg [11:0] exp_dac;
    reg        mux_check_en = 1'b0;

    always @(posedge clk) begin
        case (sel)
            2'b00:   exp_dac <= sin;
            2'b01:   exp_dac <= sqr;
            2'b10:   exp_dac <= w_tri;
            default: exp_dac <= saw;
        endcase
    end

    always @(negedge clk) begin
        if (mux_check_en && (dac_data !== exp_dac)) begin
            errors = errors + 1;
            $display("  LOI MUX t=%0t sel=%0d: dac_data=%0d, ky vong %0d",
                     $time, sel, dac_data, exp_dac);
        end
    end

    task test_mux;
        integer s;
        integer e_before;
        begin
            $display("--- Test 3: MUX chon song (kiem tra moi clock) ---");
            e_before = errors;
            ftw = 32'h0123_4567;            // tan so bat ky, khong dep
            apply_reset;
            repeat (3) @(negedge clk);
            mux_check_en = 1'b1;
            for (s = 0; s < 4; s = s + 1) begin
                sel = s[1:0];
                repeat (400) @(negedge clk);
            end
            mux_check_en = 1'b0;
            if (errors == e_before) $display("  Test 3 DAT");
            else                    $display("  Test 3 CO LOI");
        end
    endtask

    // ---------------- Test 4: reset giua chung ----------------
    task test_reset;
        integer e_before;
        begin
            $display("--- Test 4: reset giua chung ---");
            e_before = errors;
            ftw = 32'h0100_0000;
            apply_reset;
            repeat (37) @(negedge clk);     // cho phase_acc chay den gia tri khac 0
            if (saw === 12'd0) begin
                errors = errors + 1;
                $display("  LOI: phase van = 0 sau 37 clock, ftw khong tac dung?");
            end
            rst = 1'b1;
            @(negedge clk);                 // 1 canh len voi rst = 1
            if (saw !== 12'd0 || sqr !== 12'd4095 || sin !== sin_mem[0]) begin
                errors = errors + 1;
                $display("  LOI: sau reset saw=%0d sqr=%0d sin=%0d (ky vong 0/4095/%0d)",
                         saw, sqr, sin, sin_mem[0]);
            end
            rst = 1'b0;
            if (errors == e_before) $display("  Test 4 DAT");
            else                    $display("  Test 4 CO LOI");
        end
    endtask

    // ---------------- Chuong trinh chinh ----------------
    initial begin
        $dumpfile("wave.vcd");
        $dumpvars(0, tb_top_func);

        test_waveforms;

        $display("--- Test 2: tan so (f_out = ftw * 100 MHz / 2^32) ---");
        measure_period(32'd67108864, 64,  0);   // 2^26 -> 64 clk  (1,5625 MHz)
        measure_period(32'd33554432, 128, 0);   // 2^25 -> 128 clk (781,25 kHz)
        measure_period(32'd42949673, 100, 1);   // ~1 MHz -> ~100 clk

        test_mux;
        test_reset;

        $display("==============================================");
        if (errors == 0) $display("TAT CA TEST DAT");
        else             $display("CO LOI: tong cong %0d loi", errors);
        $display("==============================================");
        $finish;
    end

endmodule