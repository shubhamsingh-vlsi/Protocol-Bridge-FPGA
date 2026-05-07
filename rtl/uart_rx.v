// =============================================================================
// uart_rx.v  -  UART Receiver  (8N1, 9600 baud @ 100 MHz)
// =============================================================================

module uart_rx (
    input  wire        clk,
    input  wire        reset,
    input  wire        rx,

    output reg  [7:0]  data,
    output reg         valid    // 1-cycle pulse when full byte received
);

parameter CLKS_PER_BIT = 10416;   // 100 MHz / 9600 baud

localparam IDLE  = 2'd0;
localparam START = 2'd1;
localparam DATA  = 2'd2;
localparam STOP  = 2'd3;

reg [1:0]  state;
reg [13:0] clk_cnt;
reg [2:0]  bit_idx;
reg        rx_sync0, rx_sync1;

// ---- 2-FF synchroniser ----
always @(posedge clk) begin
    rx_sync0 <= rx;
    rx_sync1 <= rx_sync0;
end

// ---- Receiver FSM ----
always @(posedge clk) begin
    if (reset) begin
        state   <= IDLE;
        clk_cnt <= 14'd0;
        bit_idx <= 3'd0;
        data    <= 8'h00;
        valid   <= 1'b0;
    end
    else begin
        valid <= 1'b0;  // default: no new data

        case (state)

        IDLE: begin
            clk_cnt <= 14'd0;
            bit_idx <= 3'd0;
            if (rx_sync1 == 1'b0)   // detect start bit (falling edge)
                state <= START;
        end

        START: begin
            // Sample at mid-point of start bit to confirm it
            if (clk_cnt == (CLKS_PER_BIT / 2 - 1)) begin
                clk_cnt <= 14'd0;
                state   <= (rx_sync1 == 1'b0) ? DATA : IDLE;
            end
            else
                clk_cnt <= clk_cnt + 1'b1;
        end

        DATA: begin
            if (clk_cnt == CLKS_PER_BIT - 1) begin
                clk_cnt        <= 14'd0;
                data[bit_idx]  <= rx_sync1;
                if (bit_idx == 3'd7)
                    state <= STOP;
                else
                    bit_idx <= bit_idx + 1'b1;
            end
            else
                clk_cnt <= clk_cnt + 1'b1;
        end

        STOP: begin
            if (clk_cnt == CLKS_PER_BIT - 1) begin
                clk_cnt <= 14'd0;
                if (rx_sync1 == 1'b1)
                    valid <= 1'b1;   // valid stop bit -> pulse
                state <= IDLE;
            end
            else
                clk_cnt <= clk_cnt + 1'b1;
        end

        default: state <= IDLE;

        endcase
    end
end

endmodule
