`timescale 1ns / 1ps

module rgb565_to_gray (
    input wire clk,
    input wire rst,
    input wire pixel_valid,   // qualifies rgb565 as a valid pixel
    input wire [15:0] rgb565, // camera pixel in RGB565 format

    output reg [7:0] gray_pixel,  // 8-bit grayscale result
    output reg gray_valid         // asserted with gray_pixel
);

    // Split the packed RGB565 word into its three components.
    wire [4:0] red5   = rgb565[15:11];  // 5-bit red
    wire [5:0] green6 = rgb565[10:5];   // 6-bit green
    wire [4:0] blue5  = rgb565[4:0];    // 5-bit blue

    wire [7:0] red8   = {red5,   red5[4:2]};   // 5 -> 8 bits
    wire [7:0] green8 = {green6, green6[5:4]}; // 6 -> 8 bits
    wire [7:0] blue8  = {blue5,  blue5[4:2]};  // 5 -> 8 bits

    // Weighted luminance terms (ITU-R BT.601 approximation).
    // red   : 77/256 ~= 0.30
    // green : 150/256 ~= 0.59
    // blue  : 29/256 ~= 0.11
    wire [15:0] red_term   = red8   * 16'd77;
    wire [15:0] green_term = green8 * 16'd150;
    wire [15:0] blue_term  = blue8  * 16'd29;

    // Combined 16-bit luminance; dividing by 256 = taking [15:8].
    wire [15:0] gray_sum = red_term + green_term + blue_term;

    // Top byte of the sum = gray_sum / 256 (no divider needed).
    wire [7:0] gray_next = gray_sum[15:8];

    // Registered output: one cycle of latency, aligned with gray_valid.
    always @(posedge clk) begin
        if (rst) begin
            gray_pixel <= 8'd0;
            gray_valid <= 1'b0;
        end
        else begin
            gray_valid <= pixel_valid;

            if (pixel_valid)
                gray_pixel <= gray_next;
        end
    end
endmodule