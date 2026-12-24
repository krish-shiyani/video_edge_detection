`timescale 1ns / 1ps

module ov7670_interface #(
    parameter integer XCLK_HALF_PERIOD = 2
)(
    input wire clk,
    input wire rst,

    // OV7670 camera inputs
    input wire cam_pclk,                // pixel clock
    input wire cam_vsync,               // Vertical sync
    input wire cam_href,                // Horizontal reference
    input wire [7:0] cam_data,

    // Camera clock output
    output reg cam_xclk,                // Master system clock input to drive the sensor

    // RGB565 output
    output reg [15:0] rgb565,           // series colour output
    output reg pixel_valid              // verify the pixel is coming
);

    // 1. XCLK generation-----------------------------
    localparam integer CW = (XCLK_HALF_PERIOD <= 1) ? 1 : $clog2(XCLK_HALF_PERIOD);
    reg [CW-1:0] xclk_counter;

    always @(posedge clk) begin
        if (rst) begin
            xclk_counter <= 0;
            cam_xclk <= 0;
        end
        else begin
            if (xclk_counter == XCLK_HALF_PERIOD - 1) begin
                xclk_counter <= 0;
                cam_xclk <= ~cam_xclk;
            end
            else begin
                xclk_counter <= xclk_counter + 1'b1;
            end
        end
    end

    // 2. RGB565 byte capture----------------------------
    reg [7:0] first_byte;
    reg byte_select;

    always @(posedge cam_pclk) begin
        if (rst) begin
            first_byte <= 8'd0;
            byte_select <= 1'b0;
            rgb565 <= 16'd0;
            pixel_valid <= 1'b0;
        end
        else begin
            pixel_valid <= 1'b0;
            
            if (cam_vsync) begin
                byte_select <= 1'b0;
            end
            else if (!cam_href) begin
                byte_select <= 1'b0;
            end
            else if (!byte_select) begin
                first_byte <= cam_data;
                byte_select <= 1'b1;
            end
            else begin
                rgb565 <= {first_byte, cam_data};
                pixel_valid <= 1'b1;
                byte_select <= 1'b0;
            end
        end
    end
endmodule
