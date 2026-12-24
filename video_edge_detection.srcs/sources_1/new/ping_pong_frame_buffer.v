
`timescale 1ns / 1ps

module ping_pong_frame_buffer #(
    parameter integer IMG_WIDTH  = 320,
    parameter integer IMG_HEIGHT = 240,
    parameter integer ADDR_WIDTH = 17
)(
    
    input wire wr_clk,
    input wire rst,
    input wire wr_en,
    input wire [ADDR_WIDTH-1:0] wr_addr,
    input wire wr_pixel,
    input wire wr_frame_done,

    
    input wire rd_clk,
    input wire rd_en,
    input wire [ADDR_WIDTH-1:0] rd_addr,
    input wire rd_frame_start,
    output reg rd_pixel,

    
    output reg wr_busy,
    output wire frame_available
);

    localparam integer DEPTH = IMG_WIDTH * IMG_HEIGHT;
    localparam integer TOTAL_DEPTH = 2 * DEPTH;

    // Single memory with two logical frame banks.
    // Vivado is instructed to implement this memory using BRAM.
    (* ram_style = "block" *) reg frame_mem [0:TOTAL_DEPTH-1];

    reg wr_bank;
    reg rd_bank;
    reg completed_bank;

    reg request_toggle;
    reg acknowledge_toggle;

    (* ASYNC_REG = "TRUE" *) reg request_sync1, request_sync2;
    (* ASYNC_REG = "TRUE" *) reg acknowledge_sync1, acknowledge_sync2;
    (* ASYNC_REG = "TRUE" *) reg completed_sync1, completed_sync2;

    // Memory addresses for the two logical banks.
    wire [ADDR_WIDTH:0] wr_mem_addr;
    wire [ADDR_WIDTH:0] rd_mem_addr;

    assign wr_mem_addr = wr_bank ? (DEPTH + wr_addr) : wr_addr;

    assign rd_mem_addr = rd_bank ? (DEPTH + rd_addr) : rd_addr;

    assign frame_available = (request_sync2 != acknowledge_toggle);

    // WRITE CLOCK DOMAIN
    // Camera writes into the selected frame bank.
    always @(posedge wr_clk) begin
        if (rst) begin
            wr_bank <= 1'b0;
            completed_bank <= 1'b0;
            request_toggle <= 1'b0;

            acknowledge_sync1 <= 1'b0;
            acknowledge_sync2 <= 1'b0;

            wr_busy <= 1'b0;
        end
        else begin
            acknowledge_sync1 <= acknowledge_toggle;
            acknowledge_sync2 <= acknowledge_sync1;

            // Write pixel into selected memory bank.
            if (wr_en && !wr_busy && (wr_addr < DEPTH)) begin
                frame_mem[wr_mem_addr] <= wr_pixel;
            end

            // Publish completed frame.
            if (wr_frame_done && !wr_busy) begin
                completed_bank <= wr_bank;
                request_toggle <= ~request_toggle;
                wr_busy <= 1'b1;
            end

            // Wait for VGA acknowledgement.
            else if (wr_busy && (acknowledge_sync2 == request_toggle)) begin
                wr_bank <= ~completed_bank;
                wr_busy <= 1'b0;
            end
        end
    end

    // VGA / READ CLOCK DOMAIN
    // VGA reads from the completed frame bank.
    always @(posedge rd_clk) begin
        if (rst) begin
            rd_bank <= 1'b1;
            acknowledge_toggle <= 1'b0;

            request_sync1 <= 1'b0;
            request_sync2 <= 1'b0;

            completed_sync1 <= 1'b0;
            completed_sync2 <= 1'b0;

            rd_pixel <= 1'b0;
        end
        else begin
            request_sync1 <= request_toggle;
            request_sync2 <= request_sync1;

            completed_sync1 <= completed_bank;
            completed_sync2 <= completed_sync1;

            // Switch banks only at VGA frame boundary.
            if (rd_frame_start && (request_sync2 != acknowledge_toggle)) begin
                rd_bank <= completed_sync2;
                acknowledge_toggle <= request_sync2;
            end

            // Synchronous BRAM read.
            if (rd_en && (rd_addr < DEPTH)) begin
                rd_pixel <= frame_mem[rd_mem_addr];
            end
            else begin
                rd_pixel <= 1'b0;
            end
        end
    end
endmodule
