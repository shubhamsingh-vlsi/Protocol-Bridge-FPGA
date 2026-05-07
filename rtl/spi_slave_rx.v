// =============================================================================
// spi_slave_rx.v  -  SPI Slave Receiver (Mode 0: CPOL=0, CPHA=0)
// Samples MOSI on rising edge of SCLK while CS is active-low.
// =============================================================================

module spi_slave_rx (
    input  wire        clk,
    input  wire        reset,

    input  wire        mosi,
    input  wire        sclk,
    input  wire        cs,        // active LOW

    output reg  [7:0]  data,
    output reg         valid      // 1-cycle pulse when byte complete
);

// ---- 2-FF synchronisers for async SPI signals ----
reg sclk_d0, sclk_d1;
reg cs_d0,   cs_d1;
reg mosi_d0, mosi_d1;

always @(posedge clk) begin
    sclk_d0 <= sclk;  sclk_d1 <= sclk_d0;
    cs_d0   <= cs;    cs_d1   <= cs_d0;
    mosi_d0 <= mosi;  mosi_d1 <= mosi_d0;
end

// ---- Edge / level detects ----
wire sclk_rise = ( sclk_d0 && !sclk_d1);   // rising edge on system clock
wire cs_active = ~cs_d1;                    // CS low -> active

// ---- Shift register & bit counter ----
reg [7:0] shift_reg;
reg [2:0] bit_cnt;

always @(posedge clk) begin
    if (reset) begin
        shift_reg <= 8'h00;
        data      <= 8'h00;
        bit_cnt   <= 3'd0;
        valid     <= 1'b0;
    end
    else begin
        valid <= 1'b0;

        if (!cs_active) begin
            // CS de-asserted: reset for next transaction
            bit_cnt <= 3'd0;
        end
        else begin
            if (sclk_rise) begin
                shift_reg <= {shift_reg[6:0], mosi_d1};  // MSB first

                if (bit_cnt == 3'd7) begin
                    data    <= {shift_reg[6:0], mosi_d1};
                    bit_cnt <= 3'd0;
                    valid   <= 1'b1;
                end
                else begin
                    bit_cnt <= bit_cnt + 1'b1;
                end
            end
        end
    end
end

endmodule
