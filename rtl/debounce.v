// =============================================================================
// debounce.v  -  Button debouncer
// Waits COUNT_MAX cycles of stable input before updating output.
// Default: 1 000 000 cycles = 10 ms @ 100 MHz
// =============================================================================

module debounce #(
    parameter COUNT_MAX = 1_000_000
)(
    input  wire clk,
    input  wire raw,
    output reg  clean
);

localparam W = 20;

reg raw_ff0, raw_ff1;
reg [W-1:0] count;

// ---- 2-FF synchroniser ----
always @(posedge clk) begin
    raw_ff0 <= raw;
    raw_ff1 <= raw_ff0;
end

// ---- Debounce counter ----
always @(posedge clk) begin
    if (raw_ff1 == clean) begin
        count <= {W{1'b0}};
    end
    else begin
        if (count == COUNT_MAX - 1) begin
            clean <= raw_ff1;
            count <= {W{1'b0}};
        end
        else
            count <= count + 1'b1;
    end
end

endmodule
