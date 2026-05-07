// =============================================================================
// i2c_tx.v  -  Simplified I2C Transmitter (address-less, data byte only)
// SCL frequency = 100 MHz / (2 * DIV) = 200 kHz with DIV=250
// =============================================================================

module i2c_tx (
    input  wire        clk,
    input  wire        reset,
    input  wire        start,
    input  wire [7:0]  data,

    output reg         sda_oe,  // 1 = drive SDA low via IOBUF; 0 = release (hi-Z / pulled high)
    output reg         scl,
    output reg         busy
);

parameter DIV = 250;   // Half-period counter for 200 kHz SCL @ 100 MHz

localparam IDLE  = 3'd0;
localparam START = 3'd1;
localparam DATA  = 3'd2;
localparam STOP1 = 3'd3;
localparam STOP2 = 3'd4;

reg [2:0]  state;
reg [7:0]  shift_reg;
reg [2:0]  bit_cnt;
reg [15:0] div_cnt;
reg        phase;      // 0 = SCL low half, 1 = SCL high half

always @(posedge clk) begin
    if (reset) begin
        state     <= IDLE;
        shift_reg <= 8'h00;
        bit_cnt   <= 3'd0;
        div_cnt   <= 16'd0;
        phase     <= 1'b0;
        scl       <= 1'b1;
        sda_oe    <= 1'b0;
        busy      <= 1'b0;
    end
    else begin
        case (state)

        // ---- Idle: lines released ----
        IDLE: begin
            scl    <= 1'b1;
            sda_oe <= 1'b0;
            busy   <= 1'b0;
            div_cnt<= 16'd0;
            phase  <= 1'b0;

            if (start) begin
                shift_reg <= data;
                bit_cnt   <= 3'd7;
                busy      <= 1'b1;
                state     <= START;
            end
        end

        // ---- START condition: SDA falls while SCL high ----
        START: begin
            sda_oe <= 1'b1;   // pull SDA low
            scl    <= 1'b1;
            div_cnt<= 16'd0;
            phase  <= 1'b0;
            state  <= DATA;
        end

        // ---- DATA: toggle SCL, shift bits out ----
        DATA: begin
            if (div_cnt == DIV - 1) begin
                div_cnt <= 16'd0;
                phase   <= ~phase;

                if (phase == 1'b0) begin
                    // --- SCL low half: put data bit on SDA ---
                    scl    <= 1'b0;
                    sda_oe <= (shift_reg[bit_cnt] == 1'b0) ? 1'b1 : 1'b0;
                end
                else begin
                    // --- SCL high half: data valid ---
                    scl <= 1'b1;
                    if (bit_cnt == 3'd0)
                        state <= STOP1;   // last bit done
                    else
                        bit_cnt <= bit_cnt - 1'b1;
                end
            end
            else
                div_cnt <= div_cnt + 1'b1;
        end

        // ---- STOP phase 1: SDA low, SCL low ----
        STOP1: begin
            scl    <= 1'b0;
            sda_oe <= 1'b1;
            div_cnt<= 16'd0;
            state  <= STOP2;
        end

        // ---- STOP phase 2: SCL rises then SDA rises ----
        STOP2: begin
            scl    <= 1'b1;
            sda_oe <= 1'b0;   // release SDA -> STOP condition
            busy   <= 1'b0;
            state  <= IDLE;
        end

        default: state <= IDLE;

        endcase
    end
end

endmodule
