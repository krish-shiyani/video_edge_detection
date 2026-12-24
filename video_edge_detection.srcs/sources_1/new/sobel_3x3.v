
//  horizontal gradient(Gx)     vertical gradient(Gy)
//      [ -1 0 +1 ]                 [-1 -2 -1]
//      | -2 0 +2 |                 | 0  0  0|
//      [ -1 0 +1 ]                 [+1 +2 +1]


`timescale 1ns / 1ps

module sobel_3x3(
    input wire [7:0] p00, p01, p02,   // top row
    input wire [7:0] p10, p11, p12,   // middle row
    input wire [7:0] p20, p21, p22,   // bottom row

    output wire signed [10:0] gx,     // horizontal gradient
    output wire signed [10:0] gy,     // vertical gradient
    output wire [11:0] edge_strength  // |gx| + |gy| approximation
);

    wire signed [10:0] a00 = {3'b000, p00};
    wire signed [10:0] a01 = {3'b000, p01};
    wire signed [10:0] a02 = {3'b000, p02};

    wire signed [10:0] a10 = {3'b000, p10};
    wire signed [10:0] a11 = {3'b000, p11};
    wire signed [10:0] a12 = {3'b000, p12};

    wire signed [10:0] a20 = {3'b000, p20};
    wire signed [10:0] a21 = {3'b000, p21};
    wire signed [10:0] a22 = {3'b000, p22};

    // Sobel horizontal kernel:
    assign gx = -a00 + a02 - (a10 <<< 1) + (a12 <<< 1) - a20 + a22;

    // Sobel vertical kernel:
    assign gy = -a00 - (a01 <<< 1) - a02 + a20 + (a21 <<< 1) + a22;

    // Absolute value of each signed gradient (sign bit is bit 10).
    wire [10:0] abs_gx;
    wire [10:0] abs_gy;

    assign abs_gx = gx[10] ? -gx : gx;
    assign abs_gy = gy[10] ? -gy : gy;

    // Approximate gradient magnitude as |gx| + |gy|.
    assign edge_strength = {1'b0, abs_gx} + {1'b0, abs_gy};
endmodule