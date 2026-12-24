`timescale 1ns / 1ps

module btn_wave_ctrl #(
    // Thoi gian chong doi phim: 2,000,000 chu ky @ 100 MHz = 20 ms
    parameter integer DEBOUNCE_CYCLES = 2_000_000
)(
    input  wire        clk,          // Clock he thong 100 MHz
    input  wire [3:0]  btn,          // BTN0: Doi song | BTN1: Tang f | BTN2: Giam f | BTN3: Reset
    input  wire        sw_vio_mode,  // SW0 = 0: Dieu khien bang nut cung | SW0 = 1: Dieu khien bang VIO
    // Tin hieu tu VIO (giu nguyen tinh nang dieu khien qua may tinh khi SW0 = 1)
    (* X_INTERFACE_IGNORE = "true" *) input  wire        vio_rst,
    input  wire [1:0]  vio_sel,
    input  wire [31:0] vio_ftw,
    // Ngo ra dieu khien DDS & DAC
    (* X_INTERFACE_IGNORE = "true" *) output wire        rst_out,
    output wire [1:0]  sel_out,
    output wire [31:0] ftw_out,
    // 4 den LED don (LD7..LD4) hien thi dang song dang phat
    output reg  [3:0]  led
);

    // 1. Dong bo 2 tang Flip-Flop tranh metastable cho tin hieu co hoc
    reg [3:0] btn_s1  = 4'b0000;
    reg [3:0] btn_s2  = 4'b0000;
    reg       sw_s1   = 1'b0;
    reg       sw_s2   = 1'b0;

    always @(posedge clk) begin
        btn_s1 <= btn;
        btn_s2 <= btn_s1;
        sw_s1  <= sw_vio_mode;
        sw_s2  <= sw_s1;
    end

    // 2. Bo chong doi phim (Debounce 20 ms) + phat hien suon nhan (Rising Edge) cho tung nut BTN0..BTN3
    reg  [3:0]  btn_deb   = 4'b0000;
    reg  [3:0]  btn_prev  = 4'b0000;
    wire [3:0]  btn_pulse;
    reg  [20:0] db_cnt [0:3];

    integer k;
    initial begin
        for (k = 0; k < 4; k = k + 1)
            db_cnt[k] = 21'd0;
    end

    genvar i;
    generate
        for (i = 0; i < 4; i = i + 1) begin : gen_debounce
            always @(posedge clk) begin
                if (btn_s2[i] == btn_deb[i]) begin
                    db_cnt[i] <= 21'd0;
                end else if (db_cnt[i] >= DEBOUNCE_CYCLES - 1) begin
                    btn_deb[i] <= btn_s2[i];
                    db_cnt[i]  <= 21'd0;
                end else begin
                    db_cnt[i] <= db_cnt[i] + 21'd1;
                end
                btn_prev[i] <= btn_deb[i];
            end
            assign btn_pulse[i] = btn_deb[i] & ~btn_prev[i];
        end
    endgenerate

    // 3. Thanh ghi chon dang song va nac tan so o che do nut cung
    // Mac dinh khi cap nguon: Song Sin (2'b00) tai tan so 200 Hz (nac 3'd2)
    reg [1:0] hw_sel      = 2'b00;
    reg [2:0] freq_idx    = 3'd2;
    reg [31:0] hw_ftw     = 32'h0000_218E;

    always @(posedge clk) begin
        // BTN0: Chuyen vong 4 dang song (00: Sin -> 01: Vuong -> 10: Tam giac -> 11: Rang cua)
        if (btn_pulse[0])
            hw_sel <= hw_sel + 2'd1;

        // BTN1: Tang tan so | BTN2: Giam tan so
        if (btn_pulse[1] && !btn_pulse[2]) begin
            if (freq_idx < 3'd7)
                freq_idx <= freq_idx + 3'd1;
        end else if (btn_pulse[2] && !btn_pulse[1]) begin
            if (freq_idx > 3'd0)
                freq_idx <= freq_idx - 3'd1;
        end
    end

    // Bang 8 nac tan so chuan (FTW = round(f_out * 2^32 / 100_000_000))
    always @(*) begin
        case (freq_idx)
            3'd0: hw_ftw = 32'h0000_0863; //   50 Hz (~1736 mau/chu ky)
            3'd1: hw_ftw = 32'h0000_10C7; //  100 Hz (~ 868 mau/chu ky)
            3'd2: hw_ftw = 32'h0000_218E; //  200 Hz (~ 434 mau/chu ky - Mac dinh)
            3'd3: hw_ftw = 32'h0000_53E3; //  500 Hz (~ 174 mau/chu ky)
            3'd4: hw_ftw = 32'h0000_6A33; //  633 Hz (~ 137 mau/chu ky)
            3'd5: hw_ftw = 32'h0000_A7C6; // 1000 Hz (~  87 mau/chu ky)
            3'd6: hw_ftw = 32'h0001_4F8B; // 2000 Hz (~  43 mau/chu ky)
            3'd7: hw_ftw = 32'h0003_46DC; // 5000 Hz (~  17 mau/chu ky)
            default: hw_ftw = 32'h0000_218E;
        endcase
    end

    // 4. MUX chon che do: SW0 = 0 -> Nut cung tren board | SW0 = 1 -> VIO tren may tinh
    assign rst_out = sw_s2 ? vio_rst : btn_deb[3];
    assign sel_out = sw_s2 ? vio_sel : hw_sel;
    assign ftw_out = sw_s2 ? vio_ftw : hw_ftw;

    // 5. Giai ma One-Hot ra 4 den LED don (LD4..LD7) bao dang song hien tai
    always @(*) begin
        case (sel_out)
            2'b00: led = 4'b0001; // LD4 sang: Song Sin
            2'b01: led = 4'b0010; // LD5 sang: Song Vuong
            2'b10: led = 4'b0100; // LD6 sang: Song Tam giac
            2'b11: led = 4'b1000; // LD7 sang: Song Rang cua
        endcase
    end

endmodule
