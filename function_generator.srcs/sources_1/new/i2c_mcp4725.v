`timescale 1ns / 1ps

module i2c_mcp4725 #(
    // Dia chi I2C 7-bit mac dinh cua CJMCU-MCP4725 la 0x60 (neu mach dung ma A1 thi doi thanh 7'h62)
    parameter [6:0] I2C_ADDR   = 7'h60,
    // Chia xung Fast-Mode (~403 kHz) khi khoi tao va gui ma High-Speed Master Code (0000_1000)
    parameter integer CLK_DIV    = 62,
    // Chia xung High-Speed Continuous Streaming: DIV_HS=16 -> f_SCL = 1.5625 MHz (~86.8 kSPS, nhanh hon 6.25 lan)
    parameter integer CLK_DIV_HS = 16
)(
    input  wire        clk,       // Clock he thong 100 MHz
    input  wire        rst,       // Tin hieu Reset (cung chan rst cua dds_core_0)
    input  wire [11:0] dac_data,  // Du lieu song 12-bit tu dds_core_0
    output reg         i2c_scl,   // Chan xung nhip I2C SCL
    inout  wire        i2c_sda    // Chan du lieu I2C SDA
);

    // Chon toc do xung nhip: Fast-Mode khi handshake, High-Speed khi truyen mau lien tuc
    reg        hs_mode = 1'b0;
    reg  [7:0] clk_cnt = 8'd0;
    reg  [1:0] phase   = 2'd0;
    wire [7:0] cur_div = hs_mode ? CLK_DIV_HS[7:0] : CLK_DIV[7:0];
    wire       tick    = (clk_cnt >= cur_div - 8'd1);

    always @(posedge clk) begin
        if (rst) begin
            clk_cnt <= 8'd0;
            phase   <= 2'd0;
        end else if (tick) begin
            clk_cnt <= 8'd0;
            phase   <= phase + 2'd1;
        end else begin
            clk_cnt <= clk_cnt + 8'd1;
        end
    end

    // Cac trang thai I2C High-Speed + Continuous Fast-Mode Write (theo Datasheet MCP4725 Muc 5.4 & 6.1.1)
    localparam [2:0] ST_START_HS  = 3'd0, // Tao START o Fast-Mode (~403 kHz)
                     ST_MCODE     = 3'd1, // Gui HS Master Code (0000_1000) + NACK de bat che do High-Speed
                     ST_REP_START = 3'd2, // Tao Repeated START (Sr) va chuyen sang xung High-Speed (1.5625 MHz)
                     ST_ADDR      = 3'd3, // Gui dia chi MCP4725 {I2C_ADDR, W=0} + ACK
                     ST_STREAM    = 3'd4, // Truyen lien tuc 2048 mau (moi mau chi ton 18 xung SCL = 2 Byte + 2 ACK)
                     ST_STOP      = 3'd5; // Dinh ky STOP & dong bo lai bus moi ~23.6 ms de tu phuc hoi neu long day

    reg [2:0]  state      = ST_START_HS;
    reg [4:0]  bit_cnt    = 5'd0;
    reg [7:0]  tx_byte    = 8'h00;
    reg [15:0] sample_reg = 16'h0000;
    reg [10:0] sample_cnt = 11'd0;

    // Dieu khien khoi cung IOBUF:
    // - Khi sda_tri = 1: High-Z (tha noi bus o khe ACK / NACK / Idle de MCP4725 keo ACK an toan)
    // - Khi sda_tri = 0: Xuat muc sda_val (ho tro keo nhanh canh len o HS-Mode, khong lo tro keo yeu)
    reg  sda_tri = 1'b1;
    reg  sda_val = 1'b1;
    wire sda_in;

    IOBUF #(
        .DRIVE(12),
        .IOSTANDARD("LVCMOS33"),
        .SLEW("SLOW")
    ) u_iobuf_sda (
        .O  (sda_in),
        .IO (i2c_sda),
        .I  (sda_val),
        .T  (sda_tri)
    );

    always @(posedge clk) begin
        if (rst) begin
            state      <= ST_START_HS;
            hs_mode    <= 1'b0;
            i2c_scl    <= 1'b1;
            sda_tri    <= 1'b1;
            sda_val    <= 1'b1;
            bit_cnt    <= 5'd0;
            tx_byte    <= 8'h00;
            sample_reg <= 16'h0000;
            sample_cnt <= 11'd0;
        end else if (tick) begin
            case (state)
                // 1. Dieu kien START (Fast-Mode)
                ST_START_HS: begin
                    hs_mode <= 1'b0;
                    case (phase)
                        2'd0: begin i2c_scl <= 1'b1; sda_tri <= 1'b1; sda_val <= 1'b1; end
                        2'd1: begin i2c_scl <= 1'b1; sda_tri <= 1'b0; sda_val <= 1'b0; end // START
                        2'd2: begin i2c_scl <= 1'b1; sda_tri <= 1'b0; sda_val <= 1'b0; end
                        2'd3: begin
                            i2c_scl <= 1'b0;
                            sda_tri <= 1'b0;
                            sda_val <= 1'b0;
                            tx_byte <= 8'b0000_1000; // I2C HS-Mode Master Code
                            bit_cnt <= 5'd0;
                            state   <= ST_MCODE;
                        end
                    endcase
                end

                // 2. Gui 8-bit HS Master Code (0000_1000) + 1 khe NACK o Fast-Mode
                ST_MCODE: begin
                    if (bit_cnt < 5'd8) begin
                        case (phase)
                            2'd0: begin
                                i2c_scl <= 1'b0;
                                sda_val <= tx_byte[7];
                                sda_tri <= tx_byte[7]; // Open-Drain chuan o Fast-Mode
                            end
                            2'd1: begin i2c_scl <= 1'b1; end
                            2'd2: begin i2c_scl <= 1'b1; end
                            2'd3: begin
                                i2c_scl <= 1'b0;
                                if (bit_cnt == 5'd7)
                                    sda_tri <= 1'b1; // Tha noi ngay tai canh xuong bit thu 8 de Slave keo ACK
                                tx_byte <= {tx_byte[6:0], 1'b1};
                                bit_cnt <= bit_cnt + 5'd1;
                            end
                        endcase
                    end else begin
                        // Khe thu 9: NACK (tha noi High-Z)
                        case (phase)
                            2'd0: begin i2c_scl <= 1'b0; sda_tri <= 1'b1; sda_val <= 1'b1; end
                            2'd1: begin i2c_scl <= 1'b1; end
                            2'd2: begin i2c_scl <= 1'b1; end
                            2'd3: begin
                                i2c_scl <= 1'b0;
                                state   <= ST_REP_START;
                            end
                        endcase
                    end
                end

                // 3. Repeated START (Sr) va kich hoat xung High-Speed
                ST_REP_START: begin
                    case (phase)
                        2'd0: begin i2c_scl <= 1'b0; sda_tri <= 1'b0; sda_val <= 1'b1; end
                        2'd1: begin i2c_scl <= 1'b1; sda_tri <= 1'b1; sda_val <= 1'b1; end
                        2'd2: begin i2c_scl <= 1'b1; sda_tri <= 1'b0; sda_val <= 1'b0; end // Repeated START
                        2'd3: begin
                            i2c_scl <= 1'b0;
                            sda_tri <= 1'b0;
                            sda_val <= 1'b0;
                            hs_mode <= 1'b1; // Chuyen sang CLK_DIV_HS
                            tx_byte <= {I2C_ADDR, 1'b0};
                            bit_cnt <= 5'd0;
                            state   <= ST_ADDR;
                        end
                    endcase
                end

                // 4. Gui byte Dia chi {I2C_ADDR, W=0} + 1 khe ACK o High-Speed
                ST_ADDR: begin
                    if (bit_cnt < 5'd8) begin
                        case (phase)
                            2'd0: begin i2c_scl <= 1'b0; sda_tri <= 1'b0; sda_val <= tx_byte[7]; end
                            2'd1: begin i2c_scl <= 1'b1; end
                            2'd2: begin i2c_scl <= 1'b1; end
                            2'd3: begin
                                i2c_scl <= 1'b0;
                                if (bit_cnt == 5'd7)
                                    sda_tri <= 1'b1; // Tha noi ngay tai canh xuong bit thu 8 de Slave keo ACK
                                tx_byte <= {tx_byte[6:0], 1'b1};
                                bit_cnt <= bit_cnt + 5'd1;
                            end
                        endcase
                    end else begin
                        // Khe ACK tu MCP4725 (tha noi High-Z suot ca 4 pha)
                        case (phase)
                            2'd0: begin i2c_scl <= 1'b0; sda_tri <= 1'b1; end
                            2'd1: begin i2c_scl <= 1'b1; sda_tri <= 1'b1; end
                            2'd2: begin i2c_scl <= 1'b1; sda_tri <= 1'b1; end
                            2'd3: begin
                                i2c_scl    <= 1'b0;
                                sda_tri    <= 1'b1;
                                sample_reg <= {4'b0000, dac_data};
                                bit_cnt    <= 5'd0;
                                sample_cnt <= 11'd0;
                                state      <= ST_STREAM;
                            end
                        endcase
                    end
                end

                // 5. Continuous Fast-Mode Streaming: 18 xung SCL / mau ({4'b0000, D[11:8]} + ACK + D[7:0] + ACK)
                ST_STREAM: begin
                    if (bit_cnt == 5'd8) begin
                        // Khe ACK sau Byte cao
                        case (phase)
                            2'd0: begin i2c_scl <= 1'b0; sda_tri <= 1'b1; end
                            2'd1: begin i2c_scl <= 1'b1; sda_tri <= 1'b1; end
                            2'd2: begin i2c_scl <= 1'b1; sda_tri <= 1'b1; end
                            2'd3: begin
                                i2c_scl <= 1'b0;
                                sda_tri <= 1'b1;
                                bit_cnt <= 5'd9;
                            end
                        endcase
                    end else if (bit_cnt == 5'd17) begin
                        // Khe ACK sau Byte thap -> MCP4725 cap nhat dien ap VOUT ngay tai canh xuong SCL nay
                        case (phase)
                            2'd0: begin i2c_scl <= 1'b0; sda_tri <= 1'b1; end
                            2'd1: begin i2c_scl <= 1'b1; sda_tri <= 1'b1; end
                            2'd2: begin i2c_scl <= 1'b1; sda_tri <= 1'b1; end
                            2'd3: begin
                                i2c_scl <= 1'b0;
                                sda_tri <= 1'b1;
                                if (sample_cnt == 11'd2047) begin
                                    hs_mode <= 1'b0;
                                    state   <= ST_STOP;
                                end else begin
                                    sample_cnt <= sample_cnt + 11'd1;
                                    sample_reg <= {4'b0000, dac_data};
                                    bit_cnt    <= 5'd0;
                                end
                            end
                        endcase
                    end else begin
                        // Dich 8 bit Byte cao (bit_cnt 0..7) va 8 bit Byte thap (bit_cnt 9..16)
                        case (phase)
                            2'd0: begin i2c_scl <= 1'b0; sda_tri <= 1'b0; sda_val <= sample_reg[15]; end
                            2'd1: begin i2c_scl <= 1'b1; end
                            2'd2: begin i2c_scl <= 1'b1; end
                            2'd3: begin
                                i2c_scl    <= 1'b0;
                                if (bit_cnt == 5'd7 || bit_cnt == 5'd16)
                                    sda_tri <= 1'b1; // Tha noi ngay tai canh xuong bit thu 8 de Slave keo ACK
                                sample_reg <= {sample_reg[14:0], 1'b0};
                                bit_cnt    <= bit_cnt + 5'd1;
                            end
                        endcase
                    end
                end

                // 6. Ket thuc chuoi 2048 mau bang STOP va khoi dong lai khung HS moi
                ST_STOP: begin
                    hs_mode <= 1'b0;
                    case (phase)
                        2'd0: begin i2c_scl <= 1'b0; sda_tri <= 1'b0; sda_val <= 1'b0; end
                        2'd1: begin i2c_scl <= 1'b1; sda_tri <= 1'b0; sda_val <= 1'b0; end
                        2'd2: begin i2c_scl <= 1'b1; sda_tri <= 1'b1; sda_val <= 1'b1; end // STOP
                        2'd3: begin
                            i2c_scl <= 1'b1;
                            sda_tri <= 1'b1;
                            sda_val <= 1'b1;
                            state   <= ST_START_HS;
                        end
                    endcase
                end

                default: begin
                    state   <= ST_START_HS;
                    hs_mode <= 1'b0;
                end
            endcase
        end
    end

endmodule
