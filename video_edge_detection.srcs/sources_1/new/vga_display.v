
`timescale 1ns / 1ps

module vga_display #(
    parameter integer IMG_WIDTH  = 320,
    parameter integer IMG_HEIGHT = 240,
    parameter integer ADDR_WIDTH = 17
)(
    // Frame buffer write interface
    input wire wr_clk,
    input wire wr_en,
    input wire [ADDR_WIDTH-1:0] wr_addr,
    input wire wr_pixel,
    input  wire wr_frame_done,
    output wire wr_busy,
    output wire frame_available,

    // VGA pixel clock and reset
    input wire pixel_clk,
    input wire rst,

    // VGA synchronization outputs
    output reg vga_hsync,
    output reg vga_vsync,

    // VGA RGB outputs
    output wire [7:0] vga_red,
    output wire [7:0] vga_green,
    output wire [7:0] vga_blue
);

    // 1. VGA TIMING SIGNALS-------------------------------------------
    wire hsync;
    wire vsync;
    wire [9:0] x;
    wire [9:0] y;
    wire video_on;

    vga_controller vga_timing (
        .pixel_clk(pixel_clk),
        .rst(rst),
        .hsync(hsync),
        .vsync(vsync),
        .x(x),
        .y(y),
        .video_on(video_on)
    );

    // 2. VALID EDGE IMAGE SIZE---------------------------------------
    // The 3x3 window produces:
    // IMG_WIDTH-2 pixels per row
    // IMG_HEIGHT-2 rows
    localparam integer OUT_WIDTH  = IMG_WIDTH - 2;
    localparam integer OUT_HEIGHT = IMG_HEIGHT - 2;

    // Display the source image at 2x scale.
    wire [8:0] source_x;
    wire [7:0] source_y;

    assign source_x = x[9:1];
    assign source_y = y[9:1];

    // Only valid edge-image positions are displayed.
    wire source_valid;

    assign source_valid =
        (source_x < OUT_WIDTH) &&
        (source_y < OUT_HEIGHT);

    // 3. FRAME BUFFER READ ADDRESS-----------------------------------
    wire [ADDR_WIDTH-1:0] read_address;
    assign read_address = (source_y * IMG_WIDTH) + source_x;
    wire frame_pixel;

    // 4. FRAME BUFFER-----------------------------------------------
    ping_pong_frame_buffer #(
        .IMG_WIDTH(IMG_WIDTH),
        .IMG_HEIGHT(IMG_HEIGHT),
        .ADDR_WIDTH(ADDR_WIDTH)
    ) frame_buffer (
        .wr_clk(wr_clk),
        .rst(rst),
        .wr_en(wr_en),
        .wr_addr(wr_addr),
        .wr_pixel(wr_pixel),
        .wr_frame_done(wr_frame_done),

        .rd_clk(pixel_clk),
        .rd_en(video_on && source_valid),
        .rd_addr(read_address),
        .rd_frame_start(rd_frame_start),
        .rd_pixel(frame_pixel),

        .wr_busy(wr_busy),
        .frame_available(frame_available)
    );

    // 5. FRAME START DETECTION---------------------------------------
    // VGA timing is 800x525 total.
    // The buffer swaps only at the final pixel of a frame.
    wire rd_frame_start;

    assign rd_frame_start = (x == 10'd799) && (y == 10'd524);

    // Wait until the first completed frame is available.
    reg display_started;

    always @(posedge pixel_clk or posedge rst) begin
        if (rst) begin
            display_started <= 1'b0;
        end
        else begin
            if (rd_frame_start && frame_available)
                display_started <= 1'b1;
        end
    end

    // 6. VGA SYNC ALIGNMENT------------------------------------------
    // Align sync and active-video signals with synchronous
    // frame-memory read latency.
    reg video_on_d;

    always @(posedge pixel_clk or posedge rst) begin
        if (rst) begin
            vga_hsync <= 1'b1;
            vga_vsync <= 1'b1;
            video_on_d <= 1'b0;
        end
        else begin
            vga_hsync <= hsync;
            vga_vsync <= vsync;
            video_on_d <= video_on;
        end
    end

    // 7. VGA RGB OUTPUT----------------------------------------------
    // White edge pixels and black background.
    // Display remains black until the first frame is received.
    wire display_pixel;
    assign display_pixel = (display_started && video_on_d && frame_pixel);
    assign vga_red = display_pixel ? 8'hFF : 8'h00;
    assign vga_green = display_pixel ? 8'hFF : 8'h00;
    assign vga_blue = display_pixel ? 8'hFF : 8'h00;

endmodule
