// =============================================================================
// spi_master_tx.v  -  SPI Master Transmitter (Mode 0: CPOL=0, CPHA=0)
// SPI clock = 100 MHz / (2 * DIV) = 1 MHz with DIV=50
// =============================================================================

module spi_master_tx (
    input  wire        clk,
    input  wire        reset,
    input  wire        start,
    input  wire [7:0]  data,

    output reg         mosi,
    output reg         sclk,
    output reg         cs,      // active LOW
    output reg         busy
);

parameter DIV = 50;   // SPI clock divider half-period

localparam IDLE = 2'd0;
localparam RUN  = 2'd1;
localparam DONE = 2'd2;

reg [1:0] state;
reg [7:0] shift_reg;
reg [2:0] bit_cnt;
reg [7:0] div_cnt;

always @(posedge clk) begin
    if (reset) begin
        state     <= IDLE;
        shift_reg <= 8'h00;
        bit_cnt   <= 3'd0;
        div_cnt   <= 8'd0;
        mosi      <= 1'b0;
        sclk      <= 1'b0;
        cs        <= 1'b1;
        busy      <= 1'b0;
    end
    else begin
        case (state)

        IDLE: begin
            cs      <= 1'b1;
            sclk    <= 1'b0;
            busy    <= 1'b0;
            div_cnt <= 8'd0;

            if (start) begin
                shift_reg <= data;
                bit_cnt   <= 3'd0;
                busy      <= 1'b1;
                cs        <= 1'b0;
                mosi      <= data[7];   // pre-place MSB
                state     <= RUN;
            end
        end

        RUN: begin
            if (div_cnt == DIV - 1) begin
                div_cnt <= 8'd0;
                sclk    <= ~sclk;

                // On falling edge prepare next bit
                if (sclk == 1'b1) begin
                    if (bit_cnt < 3'd7) begin
                        bit_cnt   <= bit_cnt + 1'b1;
                        shift_reg <= {shift_reg[6:0], 1'b0};
                        mosi      <= shift_reg[6];
                    end
                    else begin
                        // All 8 bits shifted out
                        state <= DONE;
                    end
                end
            end
            else
                div_cnt <= div_cnt + 1'b1;
        end

        DONE: begin
            cs    <= 1'b1;
            sclk  <= 1'b0;
            busy  <= 1'b0;
            state <= IDLE;
        end

        default: state <= IDLE;

        endcase
    end
end

endmodule
