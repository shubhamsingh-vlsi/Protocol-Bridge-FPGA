// =============================================================================
// nexys_a7_top.v  -  Protocol Bridge Top Level
// Target : Nexys A7 (Artix-7 XC7A100T), Vivado 2021.2
//
// Mode Truth Table
// SW[1:0] | Source  | Destination | Debug Input
// ---------+---------+-------------+------------------
//   00     | UART    | SPI         | PuTTY -> UART_TXD_IN
//   01     | SPI     | I2C         | VIO internal SPI generator
//   10     | SPI     | UART        | VIO internal SPI generator
//   11     | UART    | I2C         | PuTTY -> UART_TXD_IN
//
// ILA probes all key signals; observe in Vivado Hardware Manager.
// VIO drives: vio_enable, vio_start, vio_data[7:0] for modes 01 & 10.
// =============================================================================

module nexys_a7_top(
    input  wire        CLK100MHZ,
    input  wire        BTNC,          // Active-high centre button = RESET
    input  wire [1:0]  SW,            // Mode select

    // ---- USB-UART (PuTTY) ----
    input  wire        UART_TXD_IN,   // PC TX  -> FPGA RX
    output wire        UART_RXD_OUT,  // FPGA TX -> PC RX

    // ---- Physical SPI input pins (PMOD JA) ----
    input  wire        JA0,           // MOSI in
    input  wire        JA1,           // SCLK in
    input  wire        JA2,           // CS   in  (active low)

    // ---- SPI output pins (PMOD JA) ----
    output wire        JA3,           // MOSI out
    output wire        JA4,           // SCLK out
    output wire        JA5,           // CS   out

    // ---- I2C (PMOD JB) ----
    inout  wire        JB0,           // SDA (bidirectional via IOBUF)
    output wire        JB1,           // SCL

    // ---- Status LEDs ----
    output wire [7:0]  LED
);

// =============================================================================
// 1. CLOCK
// =============================================================================
wire clk = CLK100MHZ;

// =============================================================================
// 2. RESET  (debounced, held for 2 clock cycles via shift register)
// =============================================================================
wire btn_clean;

debounce #(.COUNT_MAX(1_000_000)) DB0 (
    .clk  (clk),
    .raw  (BTNC),
    .clean(btn_clean)
);

reg [1:0] rst_pipe = 2'b11;
always @(posedge clk)
    rst_pipe <= {rst_pipe[0], btn_clean};

wire reset = rst_pipe[1];

// =============================================================================
// 3. I2C SDA IOBUF
// =============================================================================
wire sda_oe;
wire sda_in;

IOBUF SDA_BUF (
    .IO (JB0),
    .I  (1'b0),      // drive low when OE asserted
    .T  (~sda_oe),   // T=1 => hi-Z (release), T=0 => drive
    .O  (sda_in)
);

// =============================================================================
// 4. VIO  -  Virtual I/O IP (generate in IP Catalog)
//    Outputs (from PC to FPGA):
//      probe_out0 [0:0]  vio_enable  - enables internal SPI generator
//      probe_out1 [0:0]  vio_start   - one-shot trigger: send vio_data
//      probe_out2 [7:0]  vio_data    - byte to inject via SPI
// =============================================================================
wire        vio_enable;
wire        vio_start;
wire [7:0]  vio_data;

vio_0 your_instance_name_1 (
  .clk(clk),                // input wire clk
  .probe_out0(vio_enable),  // output wire [0 : 0] probe_out0
  .probe_out1(vio_start),  // output wire [0 : 0] probe_out1
  .probe_out2(vio_data)  // output wire [7 : 0] probe_out2
);

// =============================================================================
// 5. INTERNAL SPI GENERATOR
//    Active only when vio_enable=1 AND mode is 01 or 10.
//    Clocked at ~100 Hz (divcnt=500000) so the ILA can easily capture it.
// =============================================================================
wire spi_mode_sel = (SW == 2'b01) || (SW == 2'b10);

reg        spi_clk_gen  = 1'b0;
reg        spi_cs_gen   = 1'b1;
reg        spi_mosi_gen = 1'b0;

reg [7:0]  shreg   = 8'h00;
reg [3:0]  bitcnt  = 4'd0;
reg [23:0] divcnt  = 24'd0;
reg        sending = 1'b0;

reg start_d = 1'b0;

always @(posedge clk) begin
    if (reset) begin
        spi_clk_gen  <= 1'b0;
        spi_cs_gen   <= 1'b1;
        spi_mosi_gen <= 1'b0;
        shreg        <= 8'h00;
        bitcnt       <= 4'd0;
        divcnt       <= 24'd0;
        sending      <= 1'b0;
        start_d      <= 1'b0;
    end
    else begin
        // Edge detect
        start_d <= vio_start;

        // --- Trigger new byte (ONE-SHOT) ---
        if (vio_enable && spi_mode_sel && (vio_start & ~start_d) && !sending) begin
            sending      <= 1'b1;
            spi_cs_gen   <= 1'b0;
            spi_clk_gen  <= 1'b0;
            shreg        <= vio_data;
            bitcnt       <= 4'd0;
            divcnt       <= 24'd0;
            spi_mosi_gen <= vio_data[7];
        end

        else if (sending) begin
            divcnt <= divcnt + 1'b1;

            if (divcnt == 24'd200) begin
                divcnt      <= 24'd0;
                spi_clk_gen <= ~spi_clk_gen;

                if (spi_clk_gen == 1'b1) begin
                    if (bitcnt == 4'd7) begin
                        sending     <= 1'b0;
                        spi_cs_gen  <= 1'b1;
                        spi_clk_gen <= 1'b0;
                    end
                    else begin
                        bitcnt       <= bitcnt + 1'b1;
                        shreg        <= {shreg[6:0], 1'b0};
                        spi_mosi_gen <= shreg[6];
                    end
                end
            end
        end
    end
end
// =============================================================================
// 6. SPI INPUT MUX
//    Modes 01 / 10  ->  internal VIO generator (when vio_enable=1)
//    Modes 00 / 11  ->  physical PMOD JA pins
// =============================================================================
wire spi_mosi_mux = (vio_enable && spi_mode_sel) ? spi_mosi_gen : JA0;
wire spi_clk_mux  = (vio_enable && spi_mode_sel) ? spi_clk_gen  : JA1;
wire spi_cs_mux   = (vio_enable && spi_mode_sel) ? spi_cs_gen   : JA2;

// =============================================================================
// 7. CORE WIRES
// =============================================================================
wire uart_tx;
wire spi_mosi_out, spi_sclk_out, spi_cs_out;
wire i2c_scl_out;
wire uart_event, spi_event, i2c_event, fifo_event;

// =============================================================================
// 8. PROTOCOL BRIDGE CORE
// =============================================================================
protocol_bridge CORE (
    .clk          (clk),
    .reset        (reset),
    .mode         (SW),

    // UART - always physical (PuTTY) for modes 00 & 11
    .uart_rx      (UART_TXD_IN),
    .uart_tx      (uart_tx),

    // SPI INPUT - physical or VIO depending on mode / vio_enable
    .spi_mosi_in  (spi_mosi_mux),
    .spi_sclk_in  (spi_clk_mux),
    .spi_cs_in    (spi_cs_mux),

    // SPI OUTPUT
    .spi_mosi_out (spi_mosi_out),
    .spi_sclk_out (spi_sclk_out),
    .spi_cs_out   (spi_cs_out),

    // I2C
    .i2c_sda_in   (sda_in),
    .i2c_sda_oe   (sda_oe),
    .i2c_scl      (i2c_scl_out),

    // Events
    .uart_event   (uart_event),
    .spi_event    (spi_event),
    .i2c_event    (i2c_event),
    .fifo_event   (fifo_event)
);

// =============================================================================
// 9. PORT ASSIGNMENTS
// =============================================================================
assign UART_RXD_OUT = uart_tx;

assign JA3 = spi_mosi_out;
assign JA4 = spi_sclk_out;
assign JA5 = spi_cs_out;

assign JB1 = i2c_scl_out;

// =============================================================================
// 10. HEARTBEAT  (LED[7] toggles at 0.5 Hz to confirm design is running)
// =============================================================================
reg [25:0] hb_cnt = 26'd0;
reg        hb     = 1'b0;

always @(posedge clk) begin
    if (reset) begin
        hb_cnt <= 26'd0;
        hb     <= 1'b0;
    end
    else begin
        hb_cnt <= hb_cnt + 1'b1;
        if (hb_cnt == 26'd49_999_999) begin
            hb_cnt <= 26'd0;
            hb     <= ~hb;
        end
    end
end

// =============================================================================
// 11. LED EVENT STRETCHERS (keep LEDs lit for ~150 ms per event)
// =============================================================================
reg [24:0] u_cnt = 25'd0;
reg [24:0] s_cnt = 25'd0;
reg [24:0] i_cnt = 25'd0;
reg [24:0] f_cnt = 25'd0;

always @(posedge clk) begin
    if (reset) begin
        u_cnt <= 25'd0; s_cnt <= 25'd0;
        i_cnt <= 25'd0; f_cnt <= 25'd0;
    end
    else begin
        if (uart_event)      u_cnt <= 25'd15_000_000;
        else if (u_cnt > 0)  u_cnt <= u_cnt - 1'b1;

        if (spi_event)       s_cnt <= 25'd15_000_000;
        else if (s_cnt > 0)  s_cnt <= s_cnt - 1'b1;

        if (i2c_event)       i_cnt <= 25'd15_000_000;
        else if (i_cnt > 0)  i_cnt <= i_cnt - 1'b1;

        if (fifo_event)      f_cnt <= 25'd15_000_000;
        else if (f_cnt > 0)  f_cnt <= f_cnt - 1'b1;
    end
end

// =============================================================================
// 12. LED ASSIGNMENTS
// =============================================================================
assign LED[0] = SW[0];           // Mode bit 0
assign LED[1] = SW[1];           // Mode bit 1
assign LED[2] = (i_cnt > 0);    // I2C activity
assign LED[3] = (u_cnt > 0);    // UART activity
assign LED[4] = (s_cnt > 0);    // SPI activity
assign LED[5] = (f_cnt > 0);    // FIFO / data event
assign LED[6] = vio_enable;     // VIO generator armed
assign LED[7] = hb;             // Heartbeat

// =============================================================================
// 13. ILA  -  Integrated Logic Analyzer IP (generate in IP Catalog)
//
//  Probe widths must match the ILA IP configuration:
//    probe0  [1:0]   SW (mode)
//    probe1  [0:0]   uart_event
//    probe2  [0:0]   spi_event
//    probe3  [0:0]   i2c_event
//    probe4  [0:0]   fifo_event
//    probe5  [0:0]   uart_tx  (TX line back to PC)
//    probe6  [0:0]   spi_mosi_out
//    probe7  [0:0]   spi_sclk_out
//    probe8  [0:0]   spi_cs_out
//    probe9  [0:0]   sda_oe
//    probe10 [0:0]   i2c_scl_out
//    probe11 [0:0]   vio_enable
//    probe12 [0:0]   vio_start
//    probe13 [7:0]   vio_data
//    probe14 [0:0]   spi_mosi_mux  (selected SPI MOSI into core)
//    probe15 [0:0]   spi_clk_mux
//    probe16 [0:0]   spi_cs_mux
// =============================================================================
ila_0 your_instance_name (
	.clk(clk), // input wire clk


	.probe0(SW), // input wire [1:0]  probe0  
	.probe1(uart_event), // input wire [0:0]  probe1 
	.probe2(spi_event), // input wire [0:0]  probe2 
	.probe3(i2c_event), // input wire [0:0]  probe3 
	.probe4(fifo_event), // input wire [0:0]  probe4 
	.probe5(uart_tx), // input wire [0:0]  probe5 
	.probe6(spi_mosi_out), // input wire [0:0]  probe6 
	.probe7(spi_sclk_out), // input wire [0:0]  probe7 
	.probe8(spi_cs_out), // input wire [0:0]  probe8 
	.probe9(sda_oe), // input wire [0:0]  probe9 
	.probe10(i2c_scl_out), // input wire [0:0]  probe10 
	.probe11(vio_enable), // input wire [0:0]  probe11 
	.probe12(vio_start), // input wire [0:0]  probe12 
	.probe13(vio_data), // input wire [7:0]  probe13 
	.probe14(spi_mosi_mux), // input wire [0:0]  probe14 
	.probe15(spi_clk_mux), // input wire [0:0]  probe15 
	.probe16(spi_cs_mux) // input wire [0:0]  probe16
);

endmodule
