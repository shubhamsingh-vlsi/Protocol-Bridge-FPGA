// =============================================================================
// baud_gen.v  -  Baud-rate tick generator
// Default: DIV=10416 -> 9600 baud @ 100 MHz
// =============================================================================

module baud_gen #(
    parameter DIV   = 10416,
    parameter WIDTH = 14
)(
    input  wire clk,
    input  wire reset,
    output reg  tick
);

reg [WIDTH-1:0] count;

always @(posedge clk) begin
    if (reset) begin
        count <= {WIDTH{1'b0}};
        tick  <= 1'b0;
    end
    else begin
        if (count == DIV - 1) begin
            count <= {WIDTH{1'b0}};
            tick  <= 1'b1;
        end
        else begin
            count <= count + 1'b1;
            tick  <= 1'b0;
        end
    end
end

endmodule
