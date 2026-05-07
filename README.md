# Protocol Bridge on FPGA (UART ↔ SPI ↔ I2C)



Multi-protocol communication bridge implemented on the Nexys A7-100T FPGA using Verilog HDL and Vivado 2021.2.



---



# System Architecture



![Architecture](images/system_architecture.png)



---



# Overview



This project implements a reconfigurable protocol bridge capable of translating data between UART, SPI, and I2C protocols in real time.



The active communication mode is dynamically selected using hardware switches without reprogramming the FPGA.



The project was implemented and verified on the Nexys A7-100T FPGA development board using Vivado 2021.2.



---



# Supported Modes



| SW\[1:0] | Source | Destination | Description                                          |

| ------- | ------ | ----------- | ---------------------------------------------------- |

| 00      | UART   | SPI         | Character typed in PuTTY is transmitted as SPI burst |

| 01      | SPI    | I2C         | VIO-generated SPI byte converted into I2C frame      |

| 10      | SPI    | UART        | SPI byte echoed back to PuTTY through UART           |

| 11      | UART   | I2C         | UART byte converted into I2C frame                   |



---



# Features



* UART Receiver and Transmitter (9600 baud, 8N1)

* SPI Mode-0 Master and Slave

* I2C Open-Drain Transmission

* Runtime Protocol Switching

* Central FSM-Based Routing

* Vivado ILA Hardware Debugging

* VIO-Based Internal SPI Generator

* Real Hardware Verification on FPGA

* PMOD-Based External Interfaces



---



# Hardware Used



* Nexys A7-100T FPGA Board

* Xilinx Artix-7 XC7A100T

* Vivado 2021.2

* PuTTY Terminal

* Vivado Hardware Manager

* ILA and VIO IP Cores



---



# Directory Structure



```text

Protocol-Bridge-FPGA/

│

├── rtl/              -> Verilog RTL modules

├── constraints/      -> XDC constraint files

├── sim/              -> Simulation and testbench files

├── docs/             -> Report and presentation PDFs

├── ila_captures/     -> Hardware verification screenshots

├── images/           -> Architecture diagrams and waveforms

├── README.md

└── .gitignore

```



---



# RTL Modules



| Module            | Function               |

| ----------------- | ---------------------- |

| nexys_a7_top.v    | Top-level integration  |

| protocol_bridge.v | Central routing FSM    |

| uart_rx.v         | UART Receiver          |

| uart_tx.v         | UART Transmitter       |

| baud_gen.v        | UART baud generator    |

| spi_slave_rx.v    | SPI Slave Receiver     |

| spi_master_tx.v   | SPI Master Transmitter |

| i2c_tx.v          | I2C Transmitter        |

| debounce.v        | Push-button debouncer  |



---



# UART Configuration



* Baud Rate: 9600 baud

* Frame Format: 8N1

* System Clock: 100 MHz



Clock Divider:



100 MHz / 9600 = 10416 clock cycles per UART bit



---



# SPI Configuration



* SPI Mode: 0 (CPOL=0, CPHA=0)

* Clock Frequency: 1 MHz

* MSB First Transmission



---



# I2C Configuration



* SCL Frequency: 200 kHz

* START + DATA + STOP frame generation

* Open-drain SDA using IOBUF



---



# Simulation Verification



All four operating modes were verified using Vivado Simulator prior to hardware implementation.



![Simulation Waveform](sim/simulation_waveform.png)



---



# Hardware Verification Using ILA



The design was verified on real hardware using Vivado Integrated Logic Analyzer (ILA).



## Mode 00 — UART → SPI



![Mode00](ila_captures/mode00_uart_to_spi.png)



---



## Mode 01 — SPI → I2C



![Mode01](ila_captures/mode01_spi_to_i2c.png)



---



## Mode 10 — SPI → UART



![Mode10](ila_captures/mode10_spi_to_uart.png)



---



## Mode 11 — UART → I2C



![Mode11](ila_captures/mode11_uart_to_i2c.png)



---



# Debug Infrastructure



## ILA (Integrated Logic Analyzer)



* 17 probes

* 1024 sample depth

* Real-time internal signal capture

* Trigger-based waveform debugging



## VIO (Virtual Input/Output)



* Internal SPI data injection

* Real-time hardware stimulus generation

* Eliminates need for external SPI generator



---



# Key Design Concepts



* FSM-based protocol routing

* CDC synchronizers for asynchronous inputs

* UART serial communication

* SPI synchronous transfer

* I2C open-drain signaling

* Runtime protocol reconfiguration

* FPGA hardware debugging using ILA/VIO



---



# Future Improvements



* FIFO buffering

* AXI interface support

* DMA integration

* Full-duplex SPI

* I2C slave addressing

* Multi-byte packet support



---



# Authors



* Jagath S Das

* Jyoti Verma

* Shubham Singh

* Roshan Robbin



---



# License



This project is licensed under the MIT License.



