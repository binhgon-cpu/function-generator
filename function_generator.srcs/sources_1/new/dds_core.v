`timescale 1ns / 1ps

module dds_core(
    input wire clk,
    input wire rst,
    input wire [31:0] ftw,  //buoc nhay pha
    input wire [1:0] sel,  //mux 4-1 chon song: 00: sin, 01: vuong, 10: tam giac, 11: rang cua
    output wire [11:0] sin,
    output wire [11:0] sqr,
    output wire [11:0] w_tri,
    output wire [11:0] saw,
    output reg [11:0] dac_data  //dau ra 12 bit gui ra DAC
    );
    
    //bo cong tich luy pha 32 bit
    reg [31:0] phase = 32'd0;
    always @(posedge clk) begin
        if(rst)  
            phase <= 32'd0;
        else
            phase <= phase + ftw;
    end
    
    //lay 12 bit cao de tao song
    wire [11:0] phase_12b = phase[31:20];
    
    //song rang cua
    assign saw = phase_12b;
    
    //song vuong
    assign sqr = phase_12b[11] ? 12'd0 : 12'd4095;
    
    //song tam giac
    assign w_tri = phase_12b[11] ? ~{phase_12b[10:0], phase[19]}
                                 : {phase_12b[10:0], phase[19]};
                                 
    //song sin
    wire [1:0] quadrant = phase[31:30];
    wire [5:0] index = phase[29:24];
    wire [5:0] lut_addr = quadrant[0] ? ~index : index;
    
    reg [10:0] sin_lut;
    always @(*) begin
        case (lut_addr)
            6'd 0: sin_lut = 11'd  25; 6'd 1: sin_lut = 11'd  75; 6'd 2: sin_lut = 11'd 126; 6'd 3: sin_lut = 11'd 176;
            6'd 4: sin_lut = 11'd 226; 6'd 5: sin_lut = 11'd 275; 6'd 6: sin_lut = 11'd 325; 6'd 7: sin_lut = 11'd 375;
            6'd 8: sin_lut = 11'd 424; 6'd 9: sin_lut = 11'd 473; 6'd10: sin_lut = 11'd 522; 6'd11: sin_lut = 11'd 570;
            6'd12: sin_lut = 11'd 618; 6'd13: sin_lut = 11'd 666; 6'd14: sin_lut = 11'd 713; 6'd15: sin_lut = 11'd 760;
            6'd16: sin_lut = 11'd 807; 6'd17: sin_lut = 11'd 852; 6'd18: sin_lut = 11'd 898; 6'd19: sin_lut = 11'd 943;
            6'd20: sin_lut = 11'd 987; 6'd21: sin_lut = 11'd1031; 6'd22: sin_lut = 11'd1074; 6'd23: sin_lut = 11'd1116;
            6'd24: sin_lut = 11'd1158; 6'd25: sin_lut = 11'd1199; 6'd26: sin_lut = 11'd1239; 6'd27: sin_lut = 11'd1279;
            6'd28: sin_lut = 11'd1318; 6'd29: sin_lut = 11'd1356; 6'd30: sin_lut = 11'd1393; 6'd31: sin_lut = 11'd1430;
            6'd32: sin_lut = 11'd1465; 6'd33: sin_lut = 11'd1500; 6'd34: sin_lut = 11'd1533; 6'd35: sin_lut = 11'd1566;
            6'd36: sin_lut = 11'd1598; 6'd37: sin_lut = 11'd1629; 6'd38: sin_lut = 11'd1659; 6'd39: sin_lut = 11'd1688;
            6'd40: sin_lut = 11'd1716; 6'd41: sin_lut = 11'd1743; 6'd42: sin_lut = 11'd1769; 6'd43: sin_lut = 11'd1793;
            6'd44: sin_lut = 11'd1817; 6'd45: sin_lut = 11'd1840; 6'd46: sin_lut = 11'd1861; 6'd47: sin_lut = 11'd1881;
            6'd48: sin_lut = 11'd1901; 6'd49: sin_lut = 11'd1919; 6'd50: sin_lut = 11'd1936; 6'd51: sin_lut = 11'd1951;
            6'd52: sin_lut = 11'd1966; 6'd53: sin_lut = 11'd1979; 6'd54: sin_lut = 11'd1992; 6'd55: sin_lut = 11'd2003;
            6'd56: sin_lut = 11'd2012; 6'd57: sin_lut = 11'd2021; 6'd58: sin_lut = 11'd2028; 6'd59: sin_lut = 11'd2035;
            6'd60: sin_lut = 11'd2039; 6'd61: sin_lut = 11'd2043; 6'd62: sin_lut = 11'd2046; 6'd63: sin_lut = 11'd2047;
        endcase
    end 
    
    assign sin = quadrant[1] ? (12'd2047 - {1'b0, sin_lut})
                                : (12'd2048 + {1'b0, sin_lut});
    
    always @(posedge clk) begin
        case (sel)
            2'b00: dac_data <= sin;
            2'b01: dac_data <= sqr;
            2'b10: dac_data <= w_tri;
            2'b11: dac_data <= saw;
        endcase
    end
endmodule
