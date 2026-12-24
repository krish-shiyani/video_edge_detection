<div align="center">

# Video Edge Detection

![Vivado](https://img.shields.io/badge/Vivado-2025.2-blue?style=flat)
![Target](https://img.shields.io/badge/Target-xc7s15ftgb196--1-teal?style=flat)
![RTL](https://img.shields.io/badge/RTL-Verilog-orange?style=flat)
![Camera](https://img.shields.io/badge/Camera-OV7670%20320x240-lightgrey?style=flat)
![VGA](https://img.shields.io/badge/VGA-640x480%2060Hz-lightgrey?style=flat)
[![License](https://img.shields.io/badge/License-MIT-green?style=flat)](LICENSE)

This project implements a real-time streaming 3x3 Sobel edge detection system in Verilog for FPGA. It captures `320x240` RGB565 video from an OV7670 camera, converts each pixel to grayscale, computes Sobel gradients and binary edges, stores frames in a dual-bank BRAM ping-pong buffer across clock domains, and outputs a 2x-upscaled `640x480 @ 60 Hz` VGA display.

[Hardware & Software](#hardware-and-software) · [Processing Pipeline](#processing-pipeline) · [Project Layout](#project-layout) · [Open & Build](#open-and-build) · [Simulate](#simulate) · [Input & Output](#input-and-output) · [License](#license)

</div>

## Hardware and software

| Component | Specification |
| :--- | :--- |
| Development tool | Xilinx/AMD Vivado 2025.2 |
| Target board | EDGE Spartan-7 FPGA Development Board |
| Target device | `xc7s15ftgb196-1` (`XC7S15-1FTGB196C`) |
| RTL language | Verilog |
| Project format | Vivado `.xpr` |
| System clock | `50 MHz` (`20.000 ns` period) |
| VGA pixel clock | `25 MHz` (generated via `clk_wiz_0`) |
| Camera `XCLK` | `12.5 MHz` (`50 MHz` divided by 4) |

> [!NOTE]
> Vivado may use a version later than 2025.2, but synthesis and IP (`clk_wiz_0`) behavior should be verified when using a different release.

## Processing pipeline

```mermaid
flowchart LR
    CAM["OV7670 Camera"] -->|"RGB565 (cam_pclk)"| IF["ov7670_interface"]
    IF -->|"16-bit rgb565"| GRAY["rgb565_to_gray"]
    GRAY -->|"8-bit gray"| WIN["window_3x3"]
    WIN -->|"3x3 window"| SOB["sobel_3x3"]
    SOB -->|"|Gx| + |Gy|"| THR["edge_threshold"]
    THR -->|"1-bit edge"| BUF["ping_pong_frame_buffer (BRAM)"]
    BUF -->|"25 MHz vga_pixel_clk"| VGA["vga_display + vga_controller"]
    VGA -->|"4-bit RGB + Sync"| MON["VGA Monitor (640x480)"]
```

The top-level module is [top_fpga](video_edge_detection.srcs/sources_1/new/top_fpga.v). The processing stages are:

- [clk_wiz_0](video_edge_detection.srcs/sources_1/ip/clk_wiz_0/clk_wiz_0.xci) generates the `25 MHz` VGA pixel clock (`vga_pixel_clk`) from the `50 MHz` onboard oscillator (`clk`) and holds `system_rst` until locked.
- [ov7670_interface](video_edge_detection.srcs/sources_1/new/ov7670_interface.v) drives `cam_xclk` at `12.5 MHz` and captures 2-byte RGB565 pixel pairs on `cam_pclk` when `cam_href` is high and `cam_vsync` is low.
- [edge_detection_pipeline](video_edge_detection.srcs/sources_1/new/edge_detection_pipeline.v) connects the streaming edge stages in the `cam_pclk` domain:
  - [rgb565_to_gray](video_edge_detection.srcs/sources_1/new/rgb565_to_gray.v) converts 16-bit RGB565 pixels to 8-bit grayscale using `(77*R + 150*G + 29*B) >> 8`.
  - [window_3x3](video_edge_detection.srcs/sources_1/new/window_3x3.v) shifts each 8-bit grayscale pixel through two line buffers into a 3x3 image window (`318x238` valid windows for a `320x240` frame).
  - [sobel_3x3](video_edge_detection.srcs/sources_1/new/sobel_3x3.v) calculates signed horizontal (`gx`) and vertical (`gy`) Sobel gradients and approximates edge magnitude as `|gx| + |gy|`.
  - [edge_threshold](video_edge_detection.srcs/sources_1/new/edge_threshold.v) compares `edge_strength` against a threshold of `200`, outputting `255` (edge) or `0` (background).
- [ping_pong_frame_buffer](video_edge_detection.srcs/sources_1/new/ping_pong_frame_buffer.v) stores 1-bit binary edge frames in a dual-bank Block RAM (`2 x 320 x 240` bits) with toggle-handshake synchronization between `cam_pclk` and `vga_pixel_clk`.
- [vga_display](video_edge_detection.srcs/sources_1/new/vga_display.v) and [vga_controller](video_edge_detection.srcs/sources_1/new/vga_controller.v) generate `640x480 @ 60 Hz` VGA timing (`800x525` total), swap buffers on `rd_frame_start`, and scale the `318x238` edge image by 2x (`636x476` active display area).

> [!IMPORTANT]
> The project is configured for a `320x240` QVGA camera frame (`IMG_WIDTH = 320`, `IMG_HEIGHT = 240`, `THRESHOLD = 200`, `ADDR_WIDTH = 17`). Changing the input resolution requires updating `IMG_WIDTH`, `IMG_HEIGHT`, and `ADDR_WIDTH` in `top_fpga`.

## Project layout

```text
video_edge_detection/
├── video_edge_detection.xpr
└── video_edge_detection.srcs/
    ├── constrs_1/new/
    │   └── top_fpga.xdc
    ├── sim_1/new/
    │   └── tb_top_fpga.v
    └── sources_1/
        ├── ip/clk_wiz_0/
        │   └── clk_wiz_0.xci
        └── new/
            ├── top_fpga.v
            ├── ov7670_interface.v
            ├── edge_detection_pipeline.v
            ├── rgb565_to_gray.v
            ├── window_3x3.v
            ├── sobel_3x3.v
            ├── edge_threshold.v
            ├── ping_pong_frame_buffer.v
            ├── vga_controller.v
            └── vga_display.v
```

| Path | Purpose |
| :--- | :--- |
| [video_edge_detection.xpr](video_edge_detection.xpr) | Vivado project file. |
| [video_edge_detection.srcs/sources_1/new/](video_edge_detection.srcs/sources_1/new) | Synthesizable Verilog RTL modules. |
| [video_edge_detection.srcs/sources_1/ip/clk_wiz_0/](video_edge_detection.srcs/sources_1/ip/clk_wiz_0) | Clocking Wizard IP (`50 MHz` to `25 MHz`). |
| [video_edge_detection.srcs/constrs_1/new/top_fpga.xdc](video_edge_detection.srcs/constrs_1/new/top_fpga.xdc) | Pin assignments and clock constraints for EDGE Spartan-7. |
| [video_edge_detection.srcs/sim_1/new/tb_top_fpga.v](video_edge_detection.srcs/sim_1/new/tb_top_fpga.v) | Full-system Verilog simulation testbench. |
| [LICENSE](LICENSE) | MIT License. |

> [!WARNING]
> Vivado-generated directories such as `.cache`, `.runs`, `.sim`, `.hw`, logs, implementation reports, and `.dcp` checkpoints should not be committed.

## Open and build

1. Install Vivado 2025.2 or a compatible version.
2. Clone or download this repository.
3. Open `video_edge_detection.xpr` in Vivado.
4. Verify the selected part is `xc7s15ftgb196-1`.
5. Run **Synthesis** and then **Implementation**.
6. Click **Generate Bitstream** and program the EDGE Spartan-7 board via **Hardware Manager** with the OV7670 camera on `J5` and VGA monitor on `P1`.

> [!TIP]
> The source project does not require generated run folders or Vivado checkpoint files for a fresh build.

## Simulate

Open [tb_top_fpga.v](video_edge_detection.srcs/sim_1/new/tb_top_fpga.v) as the active testbench in Vivado and launch XSim:

1. Set `video_edge_detection.srcs/sim_1/new/tb_top_fpga.v` as the simulation source.
2. Launch behavioral simulation.
3. The testbench drives a `50 MHz` `clk` and `25 MHz` `cam_pclk`, waits for `vga_clk_locked`, and streams a `320x240` RGB565 frame.
4. After the frame buffer write and VGA bank swap complete, it scans one full `800x525` VGA frame and reports `FULL SYSTEM TEST PASSED` when white edge pixels are detected with zero unknown (`X`) pixels.

> [!NOTE]
> The testbench generates a synthetic `320x240` split frame (left half `16'h0000` black, right half `16'hFFFF` white) directly in Verilog to produce a vertical edge down the center of the frame.

## Input and output

| Signal | Direction | Width | Pin (EDGE Spartan-7) | Description |
| :--- | :--- | :--- | :--- | :--- |
| `clk` | Input | 1 | `H11` | `50 MHz` system clock |
| `rst` | Input | 1 | `J13` | Active-high reset (`PB2`, internal pulldown) |
| `cam_pclk` | Input | 1 | `G11` | OV7670 pixel clock |
| `cam_vsync` | Input | 1 | `H14` | OV7670 vertical sync |
| `cam_href` | Input | 1 | `H13` | OV7670 horizontal reference |
| `cam_data` | Input | 8 | `C14, D14, E13, F13, F14, G14, D13, D12` | OV7670 8-bit pixel data bus (`[7:0]`) |
| `cam_xclk` | Output | 1 | `F11` | `12.5 MHz` master clock to OV7670 |
| `vga_hsync` | Output | 1 | `C4` | VGA horizontal sync (active-low) |
| `vga_vsync` | Output | 1 | `E4` | VGA vertical sync (active-low) |
| `vga_red` | Output | 4 | `A4, C3, D3, B6` | VGA 4-bit red channel (`[3:0]`) |
| `vga_green` | Output | 4 | `B5, A2, B3, A3` | VGA 4-bit green channel (`[3:0]`) |
| `vga_blue` | Output | 4 | `C5, B1, B2, A5` | VGA 4-bit blue channel (`[3:0]`) |

## License

This project is licensed under the [MIT License](LICENSE).
