
`timescale 1ns / 1ps

module tb_top_fpga;
    // PARAMETERS
    localparam IMG_WIDTH = 320;
    localparam IMG_HEIGHT = 240;

    // INPUT SIGNALS
    reg clk;
    reg rst;
    reg cam_pclk;
    reg cam_vsync;
    reg cam_href;
    reg [7:0] cam_data;

    // OUTPUT SIGNALS
    wire cam_xclk;
    wire vga_hsync;
    wire vga_vsync;
    wire [3:0] vga_red;
    wire [3:0] vga_green;
    wire [3:0] vga_blue;

    integer row;
    integer col;
    integer i;
    integer white_pixels;
    integer unknown_pixels;

    // CLOCK GENERATION
    always #10 clk = ~clk;              // SYSTEM CLOCK = 50 MHz
    always #20 cam_pclk = ~cam_pclk;    // CAMERA PCLK = 25 MHz

    // DUT-----------------------------------------------------
    top_fpga #(
        .IMG_WIDTH(IMG_WIDTH),
        .IMG_HEIGHT(IMG_HEIGHT),
        .THRESHOLD(200),
        .ADDR_WIDTH(17)
    ) dut (
        .clk(clk),
        .rst(rst),
        .cam_pclk(cam_pclk),
        .cam_vsync(cam_vsync),
        .cam_href(cam_href),
        .cam_data(cam_data),
        .cam_xclk(cam_xclk),
        .vga_hsync(vga_hsync),
        .vga_vsync(vga_vsync),
        .vga_red(vga_red),
        .vga_green(vga_green),
        .vga_blue(vga_blue)
    );

    // CAMERA BYTE GENERATION
    task send_camera_byte;
        input [7:0] data_value;

        begin
            @(negedge cam_pclk);
            cam_data = data_value;
            @(posedge cam_pclk);
        end
    endtask

    // CAMERA PIXEL GENERATION
    task send_camera_pixel;
        input [15:0] pixel_value;

        begin
            send_camera_byte(pixel_value[15:8]);
            send_camera_byte(pixel_value[7:0]);
        end
    endtask

    // GENERATE CAMERA IMAGE
    task generate_camera_frame;
        begin
            $display("-----------------GENERATING CAMERA FRAME--------------------");

            // START CAMERA FRAME
            @(negedge cam_pclk);
            cam_vsync = 1'b0;

            for (row = 0; row < IMG_HEIGHT; row = row + 1) begin
                @(negedge cam_pclk);
                cam_href = 1'b1;

                for (col = 0; col < IMG_WIDTH; col = col + 1) begin
                    // LEFT HALF BLACK
                    // RIGHT HALF WHITE

                    if (col < IMG_WIDTH/2)
                        send_camera_pixel(16'h0000);
                    else
                        send_camera_pixel(16'hFFFF);
                end

                @(negedge cam_pclk);
                cam_href = 1'b0;

                // HORIZONTAL BLANKING
                repeat (4) @(posedge cam_pclk);
            end

            @(negedge cam_pclk);
            cam_vsync = 1'b1;
            cam_href = 1'b0;
            $display("CAMERA FRAME GENERATION COMPLETED");
        end
    endtask

    // MAIN TEST
    initial begin
        clk = 1'b0;
        cam_pclk = 1'b0;
        rst = 1'b1;
        cam_vsync = 1'b1;
        cam_href = 1'b0;
        cam_data = 8'd0;
        white_pixels = 0;
        unknown_pixels = 0;
        $display("-----------------FULL SYSTEM TEST STARTED-------------------");

        // RESET SYSTEM
        repeat (10) @(negedge clk);
        rst = 1'b0;
        $display("RESET RELEASED");
        $display("WAITING FOR VGA CLOCK LOCK");

        // WAIT FOR CLOCKING WIZARD
        wait(dut.vga_clk_locked === 1'b1);
        $display("VGA CLOCK LOCKED");

        // WAIT FOR SYSTEM RESET TO RELEASE
        repeat (10) @(negedge cam_pclk);
        $display("SYSTEM READY");

        // GENERATE CAMERA INPUT
        generate_camera_frame();

        // WAIT FOR FRAME BUFFER WRITE
        wait(dut.wr_busy == 1'b1);
        $display("FRAME BUFFER WRITE COMPLETED");

        // WAIT FOR VGA FRAME BUFFER SWAP
        wait(dut.wr_busy == 1'b0);
        $display("VGA FRAME BUFFER SWAPPED");
        $display("CHECKING VGA OUTPUT");

        // WAIT FOR VGA PIXEL CLOCK
        @(negedge dut.vga_pixel_clk);

        // SCAN ONE COMPLETE VGA FRAME
        for (i = 0; i < 800*525; i = i + 1) begin
            @(negedge dut.vga_pixel_clk);

            // COUNT WHITE EDGE PIXELS
            if (vga_red === 4'hF)
                white_pixels = white_pixels + 1;

            // CHECK UNKNOWN OUTPUT PIXELS
            if ((vga_red !== 4'h0) &&
                (vga_red !== 4'hF))
                unknown_pixels = unknown_pixels + 1;
        end

        // DISPLAY RESULTS
        $display("-----------------FULL SYSTEM TEST RESULTS-------------------");
        $display("WHITE EDGE PIXELS = %0d", white_pixels);
        $display("UNKNOWN PIXELS = %0d", unknown_pixels);

        if ((white_pixels > 0) && (unknown_pixels == 0)) begin
            $display("FULL SYSTEM TEST PASSED");
        end
        else begin
            $display("FULL SYSTEM TEST FAILED");
        end
        $finish;
    end

    // SIMULATION TIMEOUT
    initial begin
        #100000000;
        $display("ERROR: SIMULATION TIMEOUT");
        $finish;
    end
endmodule
