`timescale 1ns / 1ps

module window_3x3 #(
    parameter integer IMG_WIDTH  = 320,
    parameter integer IMG_HEIGHT = 240
)(
    input wire clk,
    input wire rst,
    input wire pixel_valid,
    input wire [7:0] pixel_in,

    output reg window_valid,

    output reg [7:0] p00, p01, p02,
    output reg [7:0] p10, p11, p12,
    output reg [7:0] p20, p21, p22
);

    // Two line buffers: store the previous two image rows
    reg [7:0] line1 [0:IMG_WIDTH-1];
    reg [7:0] line2 [0:IMG_WIDTH-1];

    // Current pixel coordinates
    reg [15:0] x;
    reg [15:0] y;

    integer i;

    always @(posedge clk) begin
        if (rst) begin
            x <= 0;
            y <= 0;
            window_valid <= 0;

            p00 <= 0; p01 <= 0; p02 <= 0;
            p10 <= 0; p11 <= 0; p12 <= 0;
            p20 <= 0; p21 <= 0; p22 <= 0;

            for (i = 0; i < IMG_WIDTH; i = i + 1) begin
                line1[i] <= 0;
                line2[i] <= 0;
            end
        end
        else begin
            // Default: no valid window
            window_valid <= 0;

            if (pixel_valid && (x < IMG_WIDTH) && (y < IMG_HEIGHT)) begin
                // Update the two line buffers
                line2[x] <= line1[x];
                line1[x] <= pixel_in;

                // At the start of every row, clear horizontal history.
                // This prevents pixels from the previous row entering
                // the current row's 3x3 window.
                if (x == 0) begin
                    p00 <= 0; p01 <= 0; p02 <= line2[x];
                    p10 <= 0; p11 <= 0; p12 <= line1[x];
                    p20 <= 0; p21 <= 0; p22 <= pixel_in;
                end
                else begin
                    p00 <= p01; p01 <= p02; p02 <= line2[x];
                    p10 <= p11; p11 <= p12; p12 <= line1[x];
                    p20 <= p21; p21 <= p22; p22 <= pixel_in;
                end

                // A complete 3x3 window is available
                if ((x >= 2) && (y >= 2))
                    window_valid <= 1;

                // Advance image coordinates
                if (x == IMG_WIDTH - 1) begin
                    x <= 0;

                    if (y == IMG_HEIGHT - 1)
                        y <= 0;
                    else
                        y <= y + 1;
                end
                else begin
                    x <= x + 1;
                end
            end
        end
    end
endmodule
