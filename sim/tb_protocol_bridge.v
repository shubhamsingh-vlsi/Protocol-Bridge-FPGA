// tb_protocol_bridge.v
`timescale 1ns/1ps

module tb_protocol_bridge;

    // ======================
    // SIGNAL DECLARATIONS
    // ======================
    reg clk = 0;
    reg reset;
    reg [1:0] mode;

    // SPI slave inputs
    reg spi_mosi_in;
    reg spi_clk_in;
    reg spi_cs_in;

    // SPI master outputs
    wire spi_mosi_out;
    wire spi_clk_out;
    wire spi_cs_out;

    // UART
    reg uart_rx;
    wire uart_tx;

    // I2C
reg i2c_sda_drive;
reg i2c_sda_data;     // ? NEW
wire i2c_sda;

assign i2c_sda = (i2c_sda_drive) ? 1'bz : i2c_sda_data;
    reg i2c_scl;

    // ======================
    // CLOCK GENERATION
    // ======================
    always #5 clk = ~clk;   // 100 MHz

    // ======================
    // DUT INSTANTIATION
    // ======================
    protocol_bridge uut (
        .clk(clk),
        .reset(reset),
        .mode(mode),

        .spi_mosi_in(spi_mosi_in),
        .spi_clk_in(spi_clk_in),
        .spi_cs_in(spi_cs_in),

        .spi_mosi_out(spi_mosi_out),
        .spi_clk_out(spi_clk_out),
        .spi_cs_out(spi_cs_out),

        .uart_rx(uart_rx),
        .uart_tx(uart_tx),

        .i2c_sda(i2c_sda),
        .i2c_scl(i2c_scl)
    );

    // ======================
    // SPI TASK (SLOW + STABLE)
    // ======================
    task spi_send_byte(input [7:0] byte);
        integer i;
        begin
            spi_cs_in = 0;

            for (i = 7; i >= 0; i = i - 1) begin
                spi_clk_in = 0;
                spi_mosi_in = byte[i];
                #50;   // ? slowed down

                spi_clk_in = 1;
                #50;   // ? slowed down
            end

            spi_clk_in = 0;
            spi_cs_in = 1;

            #100;  // ? gap between transactions
        end
    endtask

    // ======================
    // UART TASK (STABLE)
    // ======================
    task uart_send_byte(input [7:0] byte);
        integer i;
        begin
            uart_rx = 0; // start bit
            repeat (100) @(posedge clk);

            for (i = 0; i < 8; i = i + 1) begin
                uart_rx = byte[i];
                repeat (100) @(posedge clk);
            end

            uart_rx = 1; // stop bit
            repeat (100) @(posedge clk);
        end
    endtask
// ======================
// I2C TASK  
// ======================
   task i2c_send_byte(input [7:0] data);
    integer i;
    begin
        // START
        i2c_sda_drive = 1;
        i2c_sda_data  = 1;
        #50;
        i2c_scl = 1;
        #50;

        i2c_sda_drive = 0;
        i2c_sda_data  = 0;  // START
        #50;
        i2c_scl = 0;

        // DATA
        for (i = 7; i >= 0; i = i - 1) begin
            i2c_sda_drive = 0;
            i2c_sda_data  = data[i];
            #50;
            i2c_scl = 1;
            #50;
            i2c_scl = 0;
        end

        // STOP
        i2c_sda_drive = 0;
        i2c_sda_data  = 0;
        #50;
        i2c_scl = 1;
        #50;

        i2c_sda_drive = 1;  // release ? HIGH
        #50;
    end
endtask

    // ======================
    // INITIAL BLOCK
    // ======================
    initial begin

        // Initialize signals
        clk = 0;
        reset = 1;
        mode = 2'b00;

        spi_mosi_in = 0;
        spi_clk_in  = 0;
        spi_cs_in   = 1;

        uart_rx = 1;
        i2c_scl = 1;
        
        i2c_sda_drive = 1;   // release (idle high)
i2c_sda_data  = 1;

        // ======================
        // RESET SEQUENCE (FIXED)
        // ======================
        #50;
        reset = 0;
        #50;   // ? allow system to stabilize

        // ======================
        // TEST 1: SPI ? UART
        // ======================
        $display("TEST 1: SPI -> UART");
        mode = 2'b00;
        #20;
        spi_send_byte(8'hA5);
        #2000;

        // ======================
        // TEST 2: SPI ? I2C
        // ======================
        $display("TEST 2: SPI -> I2C");
        mode = 2'b01;
        #20;
        spi_send_byte(8'h5A);
        #2000;

        // ======================
        // TEST 3: UART ? SPI
        // ======================
        $display("TEST 3: UART -> SPI");
        mode = 2'b10;
        #20;
        uart_send_byte(8'h3C);
        #2000;

// TEST 4: I2C ? UART
$display("TEST 4: I2C -> UART");
mode = 2'b11;
#200;

i2c_send_byte(8'hAA);   // ? ADD THIS

#5000;

        $finish;
    end

endmodule