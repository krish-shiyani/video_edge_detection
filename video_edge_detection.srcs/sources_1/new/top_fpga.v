`timescale 1ns / 1ps

// Top module (main module)
module top_fpga #(
    parameter integer IMG_WIDTH = 320,
    parameter integer IMG_HEIGHT = 240,
    parameter integer THRESHOLD = 200,
    parameter integer ADDR_WIDTH = 17
)(
    // FPGA system clock
    input wire clk,
    input wire rst,

    // OV7670 camera interface
    input wire cam_pclk,
    input wire cam_vsync,
    input wire cam_href,
    input wire [7:0] cam_data,
    output wire cam_xclk,

    // VGA output - 4 bits per colour
    output wire vga_hsync,
    output wire vga_vsync,
    output wire [3:0] vga_red,
    output wire [3:0] vga_green,
    output wire [3:0] vga_blue
);

    // 1. VGA CLOCK GENERATION---------------------------------------
    wire vga_pixel_clk;
    wire vga_clk_locked;

    clk_wiz_0 vga_clock_generator (
        .clk_in1(clk),
        .reset(rst),
        .clk_out1(vga_pixel_clk),
        .locked(vga_clk_locked)
    );

    // Keep the system in reset until VGA clock is stable.
    wire system_rst = rst | ~vga_clk_locked;

    // 2. OV7670 CAMERA INTERFACE------------------------------------
    wire [15:0] rgb565;
    wire pixel_valid;

    ov7670_interface #(
        .XCLK_HALF_PERIOD(2)
    ) camera_interface (
        .clk(clk),
        .rst(system_rst),

        .cam_pclk(cam_pclk),
        .cam_vsync(cam_vsync),
        .cam_href(cam_href),
        .cam_data(cam_data),

        .cam_xclk(cam_xclk),
        .rgb565(rgb565),
        .pixel_valid(pixel_valid)
    );

    // 3. EDGE DETECTION PIPELINE------------------------------------
    wire [7:0] edge_pixel;
    wire edge_valid;

    wire window_valid;
    wire signed [10:0] gx;
    wire signed [10:0] gy;
    wire [11:0] edge_strength;

    edge_detection_pipeline #(
        .IMG_WIDTH(IMG_WIDTH),
        .IMG_HEIGHT(IMG_HEIGHT),
        .THRESHOLD(THRESHOLD)
    ) edge_pipeline (
        .clk(cam_pclk),
        .rst(system_rst),

        .pixel_valid(pixel_valid),
        .rgb565(rgb565),

        .edge_pixel(edge_pixel),
        .edge_valid(edge_valid),

        .window_valid(window_valid),
        .gx(gx),
        .gy(gy),
        .edge_strength(edge_strength)
    );

    // 4. FRAME BUFFER WRITE ADDRESS GENERATOR-----------------------
    localparam integer OUT_WIDTH = IMG_WIDTH - 2;
    localparam integer OUT_HEIGHT = IMG_HEIGHT - 2;

    reg cam_vsync_d;
    wire camera_frame_start = cam_vsync_d && !cam_vsync;

    reg capture_active;
    reg [15:0] write_x;
    reg [15:0] write_y;

    reg [ADDR_WIDTH-1:0] write_address;
    reg write_enable;
    reg write_pixel;
    reg write_frame_done;

    wire wr_busy;
    wire frame_available;

    always @(posedge cam_pclk) begin
        if (system_rst) begin
            cam_vsync_d <= 1'b1;
            capture_active <= 1'b0;
            write_x <= 16'd0;
            write_y <= 16'd0;
            write_address <= {ADDR_WIDTH{1'b0}};
            write_enable <= 1'b0;
            write_pixel <= 1'b0;
            write_frame_done <= 1'b0;
        end
        else begin
            cam_vsync_d <= cam_vsync;

            write_enable <= 1'b0;
            write_frame_done <= 1'b0;

            if (camera_frame_start) begin
                capture_active <= !wr_busy;
                write_x <= 16'd0;
                write_y <= 16'd0;
            end

            if (edge_valid) begin
                if (capture_active && !wr_busy) begin
                    write_address <= (write_y * IMG_WIDTH) + write_x;
                    write_pixel <= edge_pixel[7];
                    write_enable <= 1'b1;

                    if ((write_x == OUT_WIDTH - 1) &&
                        (write_y == OUT_HEIGHT - 1)) begin
                        write_frame_done <= 1'b1;
                        capture_active <= 1'b0;
                    end
                end

                if (write_x == OUT_WIDTH - 1) begin
                    write_x <= 16'd0;

                    if (write_y == OUT_HEIGHT - 1)
                        write_y <= 16'd0;
                    else
                        write_y <= write_y + 1'b1;
                end
                else begin
                    write_x <= write_x + 1'b1;
                end
            end
        end
    end

    // 5. VGA + PING-PONG FRAME BUFFER-------------------------------
    // Internal 8-bit RGB signals from VGA display module
    wire [7:0] vga_red_internal;
    wire [7:0] vga_green_internal;
    wire [7:0] vga_blue_internal;

    // Connect the upper 4 bits to the physical VGA outputs
    assign vga_red = vga_red_internal[7:4];
    assign vga_green = vga_green_internal[7:4];
    assign vga_blue = vga_blue_internal[7:4];

    vga_display #(
        .IMG_WIDTH(IMG_WIDTH),
        .IMG_HEIGHT(IMG_HEIGHT),
        .ADDR_WIDTH(ADDR_WIDTH)
    ) vga_unit (
        .wr_clk(cam_pclk),
        .wr_en(write_enable),
        .wr_addr(write_address),
        .wr_pixel(write_pixel),
        .wr_frame_done(write_frame_done),
        .wr_busy(wr_busy),
        .frame_available(frame_available),

        .pixel_clk(vga_pixel_clk),
        .rst(system_rst),

        .vga_hsync(vga_hsync),
        .vga_vsync(vga_vsync),
        .vga_red(vga_red_internal),
        .vga_green(vga_green_internal),
        .vga_blue(vga_blue_internal)
    );

endmodule
