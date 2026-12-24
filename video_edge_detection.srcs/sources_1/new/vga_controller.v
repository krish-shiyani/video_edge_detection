`timescale 1ns / 1ps

module vga_controller (
    input wire pixel_clk,   // VGA pixel clock
    input wire rst,         // resets both counters to (0,0)

    output wire hsync,      // horizontal sync (active LOW)
    output wire vsync,      // vertical sync (active LOW)

    output wire [9:0] x,    // current horizontal pixel coordinate
    output wire [9:0] y,    // current vertical pixel coordinate

    output wire video_on    // 1 when inside the 640x480 visible area
);

    // VGA 640x480 @ 60 Hz timing parameters.
    localparam H_VISIBLE = 640;   // active pixels per line
    localparam H_FRONT   = 16;    // front-porch pixels
    localparam H_SYNC    = 96;    // sync-pulse pixels
    localparam H_BACK    = 48;    // back-porch pixels
    localparam H_TOTAL   = 800;   // total pixels per line

    localparam V_VISIBLE = 480;   // active lines per frame
    localparam V_FRONT   = 10;    // front-porch lines
    localparam V_SYNC    = 2;     // sync-pulse lines
    localparam V_BACK    = 33;    // back-porch lines
    localparam V_TOTAL   = 525;   // total lines per frame

    reg [9:0] h_count;  // horizontal counter (0..H_TOTAL-1)
    reg [9:0] v_count;  // vertical counter (0..V_TOTAL-1)

    always @(posedge pixel_clk or posedge rst) begin
        if (rst) begin
            h_count <= 10'd0;
            v_count <= 10'd0;
        end
        else begin
            if (h_count == H_TOTAL - 1) begin
                h_count <= 10'd0;
                if (v_count == V_TOTAL - 1)
                    v_count <= 10'd0;
                else
                    v_count = v_count + 1'b1;
            end
            else begin
                h_count <= h_count + 1'b1;
            end
        end
    end

    assign hsync = ~((h_count >= H_VISIBLE + H_FRONT) && (h_count <  H_VISIBLE + H_FRONT + H_SYNC));
    assign vsync = ~((v_count >= V_VISIBLE + V_FRONT) && (v_count <  V_VISIBLE + V_FRONT + V_SYNC));

    // Expose the counters as the current pixel coordinate.
    assign x = h_count;
    assign y = v_count;

    // video_on is high only within the visible 640x480 region.
    assign video_on = (h_count < H_VISIBLE) && (v_count < V_VISIBLE);
endmodule
