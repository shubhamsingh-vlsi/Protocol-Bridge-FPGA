// =============================================================================
// uart_tx.v  -  UART Transmitter  (8N1)
// Clocked by external baud_tick (one tick per bit period).
// =============================================================================

module uart_tx (
    input  wire        clk,
    input  wire        reset,
    input  wire        tx_start,
    input  wire [7:0]  tx_data,
    input  wire        baud_tick,

    output reg         tx,
    output reg         busy,
    output reg         done
);

localparam IDLE  = 3'd0;
localparam START = 3'd1;
localparam DATA  = 3'd2;
localparam STOP  = 3'd3;
localparam DONE  = 3'd4;

reg [2:0] state;
reg [2:0] bit_idx;
reg [7:0] shifter;

always @(posedge clk) begin
    if (reset) begin
        tx      <= 1'b1;   // idle line high
        busy    <= 1'b0;
        done    <= 1'b0;
        state   <= IDLE;
        bit_idx <= 3'd0;
        shifter <= 8'h00;
    end
    else begin
        done <= 1'b0;

        case (state)

        IDLE: begin
            tx   <= 1'b1;
            busy <= 1'b0;
            if (tx_start) begin
                busy    <= 1'b1;
                shifter <= tx_data;
                bit_idx <= 3'd0;
                state   <= START;
            end
        end

        START: begin
            if (baud_tick) begin
                tx    <= 1'b0;    // start bit
                state <= DATA;
            end
        end

        DATA: begin
            if (baud_tick) begin
                tx      <= shifter[0];
                shifter <= {1'b0, shifter[7:1]};   // LSB first
                if (bit_idx == 3'd7)
                    state <= STOP;
                else
                    bit_idx <= bit_idx + 1'b1;
            end
        end

        STOP: begin
            if (baud_tick) begin
                tx    <= 1'b1;   // stop bit
                state <= DONE;
            end
        end

        DONE: begin
            if (baud_tick) begin
                done  <= 1'b1;
                busy  <= 1'b0;
                state <= IDLE;
            end
        end

        default: state <= IDLE;

        endcase
    end
end

endmodule
