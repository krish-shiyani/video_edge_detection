`timescale 1ns / 1ps

module edge_detection_pipeline #(
    parameter integer IMG_WIDTH = 320,
    parameter integer IMG_HEIGHT = 240,
    parameter integer THRESHOLD = 200
)(
    input wire clk,
    input wire rst,

    input wire pixel_valid,
    input wire [15:0] rgb565,

    output wire [7:0] edge_pixel,
    output wire edge_valid,

    output wire window_valid,
    output wire signed [10:0] gx,
    output wire signed [10:0] gy,
    output wire [11:0] edge_strength
);

    // 1. RGB565 TO GRAYSCALE---------------------------
    wire [7:0] gray_pixel;
    wire gray_valid;

    rgb565_to_gray grayscale_unit (
        .clk(clk),
        .rst(rst),
        .pixel_valid(pixel_valid),
        .rgb565(rgb565),
        .gray_pixel(gray_pixel),
        .gray_valid(gray_valid)
    );
    
    // 2. 3x3 SLIDING WINDOW-----------------------------
    wire [7:0] p00, p01, p02;
    wire [7:0] p10, p11, p12;
    wire [7:0] p20, p21, p22;

    window_3x3 #(
        .IMG_WIDTH(IMG_WIDTH),
        .IMG_HEIGHT(IMG_HEIGHT)
    ) window_unit (
        .clk(clk),
        .rst(rst),
        .pixel_valid(gray_valid),
        .pixel_in(gray_pixel),

        .window_valid(window_valid),

        .p00(p00), .p01(p01), .p02(p02),
        .p10(p10), .p11(p11), .p12(p12),
        .p20(p20), .p21(p21), .p22(p22)
    );

    // 3. SOBEL EDGE DETECTOR----------------------------
    sobel_3x3 sobel_unit (
        .p00(p00), .p01(p01), .p02(p02),
        .p10(p10), .p11(p11), .p12(p12),
        .p20(p20), .p21(p21), .p22(p22),

        .gx(gx),
        .gy(gy),
        .edge_strength(edge_strength)
    );

    // 4. EDGE THRESHOLD----------------------------------
    // Sobel maximum magnitude is 2040.
    // Therefore edge_strength[10:0] safely contains it.
    edge_threshold #(
        .THRESHOLD(THRESHOLD)
    ) threshold_unit (
        .edge_strength(edge_strength[10:0]),
        .pixel_valid(window_valid),

        .edge_pixel(edge_pixel),
        .edge_valid(edge_valid)
    );

endmodule
