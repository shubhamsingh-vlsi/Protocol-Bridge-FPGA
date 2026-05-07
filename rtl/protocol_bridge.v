// =============================================================================
// protocol_bridge.v  -  Core routing / bridge logic
//
// Mode | Source | Destination
// -----+--------+------------
//  00  | UART   | SPI
//  01  | SPI    | I2C
//  10  | SPI    | UART
//  11  | UART   | I2C
// =============================================================================

module protocol_bridge (
    input  wire        clk,
    input  wire        reset,
    input  wire [1:0]  mode,

    // UART
    input  wire        uart_rx,
    output wire        uart_tx,

    // SPI INPUTS  (from slave-rx side)
    input  wire        spi_mosi_in,
    input  wire        spi_sclk_in,
    input  wire        spi_cs_in,

    // SPI OUTPUTS (to master-tx side)
    output wire        spi_mosi_out,
    output wire        spi_sclk_out,
    output wire        spi_cs_out,

    // I2C
    input  wire        i2c_sda_in,
    output wire        i2c_sda_oe,
    output wire        i2c_scl,

    // EVENT OUTPUTS (1-cycle pulses for ILA / LED stretchers)
    output wire        uart_event,
    output wire        spi_event,
    output wire        i2c_event,
    output wire        fifo_event
);

// =============================================================================
// UART RX
// =============================================================================
wire [7:0] uart_rx_data;
wire       uart_rx_valid;

uart_rx U_RX (
    .clk   (clk),
    .reset (reset),
    .rx    (uart_rx),
    .data  (uart_rx_data),
    .valid (uart_rx_valid)
);

// =============================================================================
// BAUD GENERATOR  (9600 baud @ 100 MHz  ->  DIV = 10416)
// =============================================================================
wire baud_tick;

baud_gen #(.DIV(10416), .WIDTH(14)) BAUD0 (
    .clk   (clk),
    .reset (reset),
    .tick  (baud_tick)
);

// =============================================================================
// UART TX
// TX data source depends on mode:
//   mode 10 (SPI->UART) : send spi_rx_data
//   other               : field not used, but we still wire spi_rx_data in
// =============================================================================
wire [7:0] spi_rx_data;
wire       spi_rx_valid;

reg  uart_tx_start;
wire uart_busy;

uart_tx U_TX (
    .clk      (clk),
    .reset    (reset),
    .tx_start (uart_tx_start),
    .tx_data  (spi_rx_data),     // mode 10: SPI received byte -> UART out
    .baud_tick(baud_tick),
    .tx       (uart_tx),
    .busy     (uart_busy),
    .done     ()
);

// =============================================================================
// SPI SLAVE RX  (listens on mosi/sclk/cs inputs)
// =============================================================================
spi_slave_rx SPI_RX (
    .clk   (clk),
    .reset (reset),
    .mosi  (spi_mosi_in),
    .sclk  (spi_sclk_in),
    .cs    (spi_cs_in),
    .data  (spi_rx_data),
    .valid (spi_rx_valid)
);

// =============================================================================
// SPI MASTER TX  (drives mosi/sclk/cs outputs)
// TX data = uart_rx_data for mode 00 (UART->SPI)
// =============================================================================
reg  spi_start;
wire spi_busy;

spi_master_tx SPI_TX (
    .clk   (clk),
    .reset (reset),
    .start (spi_start),
    .data  (uart_rx_data),
    .mosi  (spi_mosi_out),
    .sclk  (spi_sclk_out),
    .cs    (spi_cs_out),
    .busy  (spi_busy)
);

// =============================================================================
// I2C TX
// Data source:
//   mode 01 (SPI->I2C) : spi_rx_data
//   mode 11 (UART->I2C): uart_rx_data
// =============================================================================
reg  i2c_start;
wire i2c_busy;

i2c_tx I2C_TX (
    .clk    (clk),
    .reset  (reset),
    .start  (i2c_start),
    .data   ((mode == 2'b01) ? spi_rx_data : uart_rx_data),
    .sda_oe (i2c_sda_oe),
    .scl    (i2c_scl),
    .busy   (i2c_busy)
);

// =============================================================================
// CONTROL FSM  -  route received data to the correct transmitter
// =============================================================================
always @(posedge clk) begin
    if (reset) begin
        spi_start     <= 1'b0;
        uart_tx_start <= 1'b0;
        i2c_start     <= 1'b0;
    end
    else begin
        // Default: deassert all starts
        spi_start     <= 1'b0;
        uart_tx_start <= 1'b0;
        i2c_start     <= 1'b0;

        case (mode)
            2'b00: // UART -> SPI
                if (uart_rx_valid && !spi_busy)
                    spi_start <= 1'b1;

            2'b01: // SPI -> I2C
                if (spi_rx_valid && !i2c_busy)
                    i2c_start <= 1'b1;

            2'b10: // SPI -> UART
                if (spi_rx_valid && !uart_busy)
                    uart_tx_start <= 1'b1;

            2'b11: // UART -> I2C
                if (uart_rx_valid && !i2c_busy)
                    i2c_start <= 1'b1;
        endcase
    end
end

// =============================================================================
// EVENT PULSES  (1-cycle strobes visible on ILA and LED stretchers)
// =============================================================================
assign uart_event = uart_rx_valid | uart_tx_start;
assign spi_event  = spi_rx_valid  | spi_start;
assign i2c_event  = i2c_start;
assign fifo_event = uart_rx_valid | spi_rx_valid;

endmodule
