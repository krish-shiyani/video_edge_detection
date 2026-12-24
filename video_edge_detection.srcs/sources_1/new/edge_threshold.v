`timescale 1ns / 1ps

// threshold and binarizes the result:
//   - edge_pixel = 255 (white) when strength >= THRESHOLD  -> edge
//   - edge_pixel =   0 (black) when strength <  THRESHOLD  -> background

module edge_threshold #(
    parameter THRESHOLD = 200
)(
    input wire [10:0] edge_strength,  // Sobel magnitude from sobel_3x3
    input wire pixel_valid,           // qualifies edge_strength as valid

    output reg [7:0] edge_pixel,      // 255 = edge, 0 = background
    output reg edge_valid             // asserted alongside edge_pixel
);

    always @(*) begin
        // Default outputs
        edge_pixel = 8'd0;
        edge_valid = 1'b0;

        if (pixel_valid) begin
            if (edge_strength >= THRESHOLD)
                edge_pixel = 8'd255;  // strong enough gradient -> edge
            else
                edge_pixel = 8'd0;    // below threshold -> background
            edge_valid = 1'b1;        // output is valid this cycle
        end
    end
endmodule
