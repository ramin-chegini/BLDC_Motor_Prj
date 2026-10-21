# BLDC Motor FPGA Project

This project contains VHDL for a three-phase BLDC motor controller, a four-channel parallel ADC interface, and **RS232 / RS422 serial packet engines**. The target in the supplied Xilinx ISE 14.7 project is **Spartan-3 XC3S400-4 TQ144**. The implementation top is `BLDC_HDL_TopM`.

The current motor logic performs Hall-based six-step commutation with fixed PWM settings. The serial logic is a partial protocol demonstrator: it recognizes a restricted request format and attempts to return a fixed read-ID example. It does not implement serial motor positioning, current reporting, or device configuration.

This document transcribes the serial specification from all five scanned pages of the local `protocol.pdf`, describes the actual RTL separately, and records discrepancies. PDF files remain local and are excluded from Git. The protocol details below can be used without the PDF. No simulation, synthesis, implementation, or hardware programming was performed for this documentation change.

## Project layout

| Path | Purpose |
| --- | --- |
| `HDL/BLDC_HDL_TopM.vhd` | Board integration, clock/reset wiring, serial interfaces, commutation and ADC instances |
| `HDL/BLDC_3Phase_SpeedCtrl.vhd` | Hall filtering and CW/CCW commutation selection |
| `HDL/PWM_Generator.vhd` | Clock-count PWM with forced-low and forced-high modes |
| `HDL/DebounceRiseTime.vhd` | Hall input stability filter |
| `HDL/AD7606_DataSampling.vhd` | Four 16-bit parallel ADC sample reads |
| **`HDL/UART.vhd`** | **Shared asynchronous serial byte transmitter/receiver** |
| **`HDL/RS232_SendRecvPkt.vhd`** | **Five-byte request parser and fixed seven-byte reply** |
| **`HDL/RS422_SendRecvPkt.vhd`** | **Similar packet engine with fixed transceiver enables** |
| `HDL/*_tb.vhd` | Existing manual waveform benches; not executed for this work |
| `IP/` | Supplied Xilinx core settings, wrappers, constraints and netlists |
| `Prj/BLDC_Motor.xise` | ISE project and source associations |
| `Prj/BLDC_HDL_TopM.ucf` | Board pin assignments and LVCMOS33 I/O standards |
| `Prj/DCM_CLK_40MHz.vhd` | Generated clock wrapper used by the synthesis source manifest |
| `Prj/BLDC_HDL_TopM.prj` | Existing synthesis source manifest |
| `Sim/` | Existing waveform viewer configurations |

`AN1916.pdf`, kept locally, is Freescale's application note on Hall-based three-phase BLDC control using 56800/E controllers. It supplies motor-control background; the five-page serial specification supplies the protocol transcribed here. Neither PDF is needed to read this document.

## Clock domains and reset

The clock names are historical. The generated wrapper in `Prj/DCM_CLK_40MHz.vhd` specifies a **25 ns input period**, corresponding to 40 MHz. Its `CLK0_OUT` supplies `Clk_100MHz_B` at 40 MHz; `CLKDV_OUT`, divided by two, supplies `Clk_20MHz` at 20 MHz.

| Logic | Connected clock | Period |
| --- | --- | --- |
| **Both serial packet engines and their UARTs** | **`Clk_100MHz_B`, 40 MHz** | **25 ns** |
| Motor commutation, PWM and Hall filters | `Clk_20MHz`, 20 MHz | 50 ns |
| ADC sequencer, despite its `Clk_100MHz` port name | `Clk_20MHz`, 20 MHz | 50 ns |

`sproc_rst` asserts when the DCM is unlocked. After lock, the reset counter advances to `0x190` (400), and reset releases on the following clock edge: about 10 microseconds at 40 MHz. The older inline claim of 2 microseconds is inconsistent with that count. External `CfgRst` is declared but unused.

## Motor commutation and PWM

The top-level constants are `PRI = 0x07D0 = 2000` and `DutyCycle = 0x03E8 = 1000`. With the 20 MHz clock these represent a nominal 100 microsecond PWM period, 10 kHz frequency, and 50% duty cycle. Neither value is updated by serial commands.

`PWM_Generator` modes are `00` = low, `01` = high, `10` = PWM and `11` = low. A mode change restarts the timer. The PWM register retains its value on the mode-change edge and the terminal-count edge. There is no input range validation for `PRI = 0` or `DutyCycle > PRI`; boundary behavior must not be inferred solely from the nominal duty formula.

Each Hall input is inverted to account for the polarity described in the source, then filtered for approximately 100 stable clocks, or 5 microseconds at 20 MHz. Both edges are filtered. The filter output has no explicit reset assignment, and the filter is not a conventional two-flop synchronizer.

The commutation key is **filtered, inverted `H3 H2 H1`**, in that order. `HallSens_State` is registered, so the commutation case statement uses its preceding clock value. Direction is `0 = CW` and `1 = CCW` in the implemented controller. The top-level direction signal initializes to zero and has no active updating driver. An older top-level component comment states the reverse convention; the controller logic determines the behavior below.

| Hall key | CW high side receiving PWM | CW low side held high | CCW high side receiving PWM | CCW low side held high |
| --- | --- | --- | --- | --- |
| `001` | W | U | U | W |
| `010` | U | V | V | U |
| `011` | W | V | V | W |
| `100` | V | W | W | V |
| `101` | V | U | U | V |
| `110` | U | W | W | U |
| `000`, `111` | None | None | None | None |

Unlisted switches are commanded low. The RTL does not implement explicit gate dead-time, measured-speed feedback, an angle feedback loop, or use of `FPGA_VFO_B` as a fault interlock. The module name `SpeedCtrl` does not imply a closed-loop speed regulator.

## ADC acquisition

`AD7606_DataSampling` drives the parallel ADC control pins and holds `AD_OS = 000`. Its sequence resets the ADC, pulses conversion controls A and B, waits for BUSY high and then low, asserts chip select, and reads four words through `ADC_DB[15:0]`.

The first word is stored on a detected FRSTDATA rising edge while the first-read state is active. That state's transition condition tests the FRSTDATA level, so the distinction between its level and its capture edge matters. Remaining words are read through subsequent read-clock states. The four samples reside in `AD_Databuff(0..3)`.

The inter-conversion delay counts to `0x0F4240 = 1,000,000`: approximately 50 milliseconds at the connected 20 MHz clock, plus sequencing overhead. `SYNC_IN` concatenates channels 3 through 0 for an optional debug VIO, but that VIO instance is commented out. There is no ADC sample output port or connection to the serial reply buffer. BUSY, FRSTDATA and data are consumed without an explicit synchronizer, and the sequencer has no handshake timeout.

## **Serial electrical interface and UART settings**

The serial specification explicitly describes **RS232 at 115200 bits per second, 8N1**: eight data bits, no parity, one stop bit. The UART sends the least-significant data bit first and idles high at its FPGA logic-level pins. External circuitry supplies RS232 voltage conversion or RS422 differential signaling.

The same UART defaults are used by both packet engines: `clk_freq = 40_000_000`, `baud_rate = 115_200`, `os_rate = 16`, `d_width = 8`, and `parity = 0`. Integer division gives a 347-clock transmit baud interval, approximately 115274 baud. The receive oversampling divider is resynchronized each baud interval.

`tx_ena` requests a byte while the UART is idle. `tx_busy` indicates transmission activity. The receiver updates `rx_data` and `rx_error` at the stop-bit sample as `rx_busy` falls. `rx_error` covers start, optional parity and stop errors. Packet wrappers add framing above this byte interface; their literal byte arrays assume an eight-bit width even though the UART exposes a generic width.

The PDF does not define RS422 wiring, duplex behavior or transceiver control timing. In the RS422 wrapper, `RE_422 = 0` and `DE_422 = 1` continuously. These enable both paths if the board has an active-low receiver enable and active-high driver enable. Actual polarity and wiring require the board design; the RTL contains no direction turnaround sequence.

## **Serial protocol: five-byte command frame**

The specification's command layout is on page 1; byte numbers in this document are **one-based**, while VHDL buffers are zero-based. Each command contains command type/working mode, device ID, a data value, and a checksum.

| **Wire byte** | **Bit 7** | **Bits 6..0** | **Meaning** |
| --- | --- | --- | --- |
| **B1** | **1** | **Bits 6..2: mode[4:0]; bits 1..0: ID[8:7]** | **Mode and upper device-ID bits** |
| **B2** | **0** | **ID[6:0]** | **Lower device-ID bits** |
| **B3** | **0** | **Data[13:7]** | **Upper seven data bits** |
| **B4** | **0** | **Data[6:0]** | **Lower seven data bits** |
| **B5** | **0** | **XOR checksum** | **Integrity byte** |

```text
B1 = 0x80 | ((mode & 0x1F) << 2) | ((ID >> 7) & 0x03)
B2 = ID & 0x7F
B3 = (Data >> 7) & 0x7F
B4 = Data & 0x7F
B5 = (B1 ^ B2 ^ B3 ^ B4) & 0x7F

mode = (B1 >> 2) & 0x1F
ID   = ((B1 & 0x03) << 7) | (B2 & 0x7F)
Data = ((B3 & 0x7F) << 7) | (B4 & 0x7F)
```

The PDF calls the integrity byte **CRC**, but its formula is a **masked XOR checksum**, with no polynomial calculation. The first byte carries fields; `0x84` is one example value rather than a universal header. Continuation bytes have bit 7 clear under the specified layout. No separate footer byte is specified.

## **Serial protocol: angle and current conversion**

Pages 2-4 define the angle encoding:

```text
Data = degree * 40 + 8191
B3   = (Data >> 7) & 0x7F
B4   = Data & 0x7F

Data   = (B3 << 7) + B4
degree = (Data - 8191) / 40
```

This represents a 0.025-degree increment. Integer payload values must fit in 14 bits. The mathematical representable range is -204.775 to +204.8 degrees; that is an encoding range, not a specified mechanical travel limit. The scan gives no rounding rule or permitted mechanical range. Use an explicit rounding/range policy when implementing an encoder.

For replies, `Data1` normally carries the last received angle command and `Data2` the current angle for an angle response. Page 5 defines current readback with the same numeric offset/scale, using reply bytes B5 and B6:

```text
Data2         = (B5 << 7) + B6
current_ampere = (Data2 - 8191) / 40
```

The current increment is therefore 0.025 A under the printed formula. Command-specific examples, especially read-ID, must be interpreted according to that command rather than treating every response as angle telemetry.

## **Serial protocol: seven-byte response frame**

Pages 3-4 define a seven-byte response. The first byte and ID packing match the command structure; two 14-bit data fields follow.

| **Wire byte** | **Bit 7** | **Remaining field** |
| --- | --- | --- |
| **B1** | **1** | **mode[4:0] in bits 6..2; ID[8:7] in bits 1..0** |
| **B2** | **0** | **ID[6:0]** |
| **B3** | **0** | **Data1[13:7]** |
| **B4** | **0** | **Data1[6:0]** |
| **B5** | **0** | **Data2[13:7]** |
| **B6** | **0** | **Data2[6:0]** |
| **B7** | **0** | **Masked XOR of B1..B6, then OR with 0x40** |

```text
Data1 = (B3 << 7) + B4
Data2 = (B5 << 7) + B6
B7    = ((B1 ^ B2 ^ B3 ^ B4 ^ B5 ^ B6) & 0x7F) | 0x40
```

The response checksum differs from the command checksum: **bit 6 is forced to one by OR with `0x40`**. Bit 7 remains zero. A receiver must apply the appropriate formula for the frame direction.

## **Serial protocol: commands and worked examples**

The following frames are transcribed from pages 2 and 4. Values are hexadecimal and ordered as sent on the wire. Mode numbers in the table are **decoded from the printed header using the page 1 bit layout**; they are not an additional command enumeration supplied by the scan.

| **Operation** | **Decoded mode** | **Command bytes** | **Reply / specified behavior** |
| --- | --- | --- | --- |
| **Read device ID** | **1** | **`84 00 06 09 0B`** | **Example: `84 03 00 00 40 11 56`, identifying device 3** |
| **Set device 3 to +10 degrees** | **2** | **`88 03 43 0F 47`** | **Angle response uses commanded angle in Data1 and current angle in Data2** |
| **Program ID to 2** | **8** | **`A0 02 25 57 50`** | **No reply; follow with a read-ID request to verify** |
| **Read current from device 3** | **3** | **`8C 03 00 01 0E`** | **Example: `8C 03 00 00 40 15 5A`** |

The angle example uses `10 * 40 + 8191 = 8591 = 0x218F`, which splits into `0x43` and `0x0F` as **two seven-bit groups**, not ordinary high/low eight-bit bytes. The request checksum is `(0x88 ^ 0x03 ^ 0x43 ^ 0x0F) & 0x7F = 0x47`.

For the read-ID example, `(0x84 ^ 0x00 ^ 0x06 ^ 0x09) & 0x7F = 0x0B`. The response checksum is `((0x84 ^ 0x03 ^ 0x00 ^ 0x00 ^ 0x40 ^ 0x11) & 0x7F) | 0x40 = 0x56`. Its second byte carries ID 3.

For the current example, `Data2 = (0x40 << 7) + 0x15 = 8213`, so the printed conversion gives `(8213 - 8191) / 40 = 0.55 A`. This is example data, not a measurement from this FPGA design.

The scan expresses ID programming as `A0 (ID AND 0x7F) 25 57 50` and then chooses ID 2. **`0x50` is the valid checksum for the ID-2 example**. Recompute the checksum for a different ID; the generic XOR formula makes it dependent on B2. The fixed B3/B4 values are command-specific programming values, not an angle request.

## **Serial protocol: operational rules and source ambiguities**

The five scanned pages contain these additional requirements:

- **Page 2:** obtain the module ID before sending angle commands. A zero-angle command is stated to receive no reply.
- **Page 4:** an ID-programming command produces no reply; verify by reading the ID afterward.
- **Page 5:** ID programming is permitted only within the first **15 received commands after power-on**, counting commands of different types.
- **Page 5:** operational actuator IDs are **1 through 63**, even though the packet layout reserves nine ID bits.
- **Page 5:** after **0.2 seconds without a command**, the actuator must return to zero angle.
- **Page 5:** each received command should produce a response, subject to the explicit exceptions above. The exact resolution of this general statement against those exceptions is not further defined.

Page 2's general first-byte explanation says to place value 2 in Working Mode; page 3 repeats mode 2 for angle responses. The printed examples nevertheless use `0x84` for read-ID, `0x88` for angle and `0x8C` for current, corresponding to modes 1, 2 and 3 under the field layout. Preserve this distinction when implementing the protocol instead of applying mode 2 to every operation.

The scan does not specify an inter-byte timeout, response deadline, retransmission policy, packet queueing, rounding rule, complete error-response format, or RS422 physical-layer behavior. The initial read-ID request contains ID zero as a command-specific example despite the stated operational ID range of 1..63. No broader broadcast addressing rule is established by that example alone.

## **Serial RTL: actual receive and transmit behavior**

Both packet engines have independent five-byte receive buffers, UARTs, and transmit state machines. Their active code is substantially the same apart from the RS422 controls and optional debug declarations.

1. **Receive start:** `idle` waits for `rx_busy = 1` with no reported error; `WaitFor_RecHeader` captures the completed first byte.
2. **Header check:** `HEADER_BYTE_RDY` requires exactly `0x84`. Other mode/upper-ID combinations are rejected.
3. **Payload capture:** `RecDataPkt_Idx` detects the next byte's start, increments `Rx_index`, and `RecDataPkt` captures the completed byte with `rx_error = 0`. Buffer indices 0..4 hold wire bytes B1..B5.
4. **Checksum stage:** `Packet_CRC_Checked` registers the masked XOR of buffer entries 0..3, while combinational next-state logic compares `CRC_BYTE` with buffer entry 4.
5. **Completion:** the finished state asserts internal `sRecDataPkt_Done`. External `RecDataPkt_Done` is its logical inverse, making the exposed indication active-low.
6. **Reply trigger:** the TX FSM responds to a rising edge of internal `sRecDataPkt_Done`, feeds seven fixed bytes to the UART, waits for each `tx_busy` falling edge, and asserts `Send_Cmd_Done` at completion.

**Existing checksum timing issue:** the calculation and comparison share a state, and `CRC_BYTE` is a registered signal. On entry, the next-state logic can compare the previous packet's or initial checksum. At the edge that computes the new checksum, the state register may already take the transition derived from that stale value. The correct XOR expression alone does not establish reliable packet acceptance. This issue is documented in code; the executable logic was not changed in this work.

**Existing completion behavior:** the internal done flag is held until `RecDataPkt_Idx` clears it, rather than pulsed for one cycle. It is not cleared simply by entering idle. The external completion indication must therefore not be treated as a one-cycle active-high pulse.

**Existing TX payload:** both wrappers replay `84 03 00 00 40 11 56`, copied from the PDF's read-ID reply example. The reply is not assembled from the received ID, command data, motor state or ADC samples. The public `Start_Send_Cmd` input is unused by the active TX trigger, even though the top level connects it to a VIO output. The free-running top-level `counter(7)` signal also does not initiate packet transmission through the actual port maps.

There is no request queue. A receive-complete edge while TX is outside its waiting state can be lost. There is no inter-byte timeout, explicit mid-packet UART-error recovery, general mode decoder, continuation-byte bit-7 validation, or ID filter. `FOOTER_BYTE` is a leftover declaration and is not a protocol terminator.

## **Serial protocol coverage and missing integration**

| **Specification item** | **Current RTL status** |
| --- | --- |
| **115200 baud, 8N1** | **Default UART settings match** |
| **Five-byte request buffer** | **Present** |
| **Command masked XOR checksum** | **Formula present; calculation/comparison timing issue remains** |
| **General mode and nine-bit ID packing** | **Not decoded; B1 must equal `0x84`** |
| **Seven-byte reply with response checksum rule** | **Only a precomputed fixed example is stored** |
| **Read-ID semantics** | **Fixed example ID 3; no actual ID register or request-data validation** |
| **Angle command `0x88`** | **Rejected by current header test; no positioning loop** |
| **Current request `0x8C`** | **Rejected; ADC words are not connected to replies** |
| **ID programming `0xA0`** | **Rejected; no programming state or first-15-command counter** |
| **0.2-second return-to-zero behavior** | **Absent** |
| **Per-request responses** | **No queue; receive trigger and checksum timing limit behavior** |
| **RS422 support** | **Separate wrapper exists; the PDF specifies RS232 only** |

## Board integration and project reopening

The UCF is the authoritative supplied pin map. All listed I/O standards are LVCMOS33.

| Function | FPGA ports and package pins |
| --- | --- |
| Clock | `Clk_100MHz`: P124; intended input is 40 MHz |
| **RS232** | **`FPGA_RX232`: P80; `FPGA_TX232`: P79** |
| **RS422** | **`RX_422`: P70; `TX_422`: P63; `RE_422`: P69; `DE_422`: P68** |
| Hall inputs | H1: P20; H2: P21; H3: P4 |
| U phase | UH: P118; UL: P122 |
| V phase | VH: P135; VL: P137 |
| W phase | WH: P1; WL: P112 |
| ADC handshake/control | BUSY: P50; FRSTDATA: P47; CONVST_A: P56; CONVST_B: P55; RD: P52; CS: P51; RESET: P53 |
| ADC oversampling | OS[2:0]: P60, P59, P57 |
| ADC data | DB[15:0]: P23, P24, P25, P26, P27, P28, P30, P31, P32, P33, P35, P36, P40, P41, P44, P46 |

The EEPROM I2C outputs are held high; there is no implemented EEPROM transaction engine. `FPGA_CSC` is held low, `UH_Monitoring` is held low, and `VH_Monitoring` exposes the 20 MHz clock. `FPGA_VFO_B` is unused.

To reopen the legacy design, use ISE 14.7 with Spartan-3 support and open `Prj/BLDC_Motor.xise`. The project and source manifest refer to `../IPs/`, while this checkout's folder is `IP/`. Those paths need reconciliation in a future build setup; no project path correction was made as part of the comment/documentation work.

Use the clock wrapper in `Prj/` when following the supplied synthesis manifest: it has the `CLKDV_OUT` port required by the top level. The older `IP/DCM_CLK_40MHz/DCM_CLK_40MHz.vhd` copy lacks that port. ChipScope VIO/ICON instances in the top level require the supplied compatible Xilinx netlists; their core files are retained in Git. The supplied UCF specifies pin locations and I/O standards but no explicit system clock period constraint; the DCM generic alone is not a substitute for a complete timing-constraint review.

## Review and validation scope

Comments were added to all eight design VHDL files and the four existing test benches. They explain module responsibilities, clocks, reset, Hall ordering, PWM edge behavior, ADC acquisition, and **serial framing, checksums, triggers and implementation gaps**. The comments distinguish specification requirements from implemented behavior.

Validation for this change consists of a static comparison against the original files after removing VHDL comments, arithmetic checks of all transcribed command/reply examples, Markdown/local-link checks, and a Git whitespace check. The non-comment VHDL contents must remain identical. The PDF and its extracted review images/tools are excluded from the commit, as are ISE implementation outputs and temporary CoreGen state; required supplied IP netlists remain included.

The existing benches are manual stimulus/waveform aids rather than assertion-based protocol coverage. In particular, the serial bench loops RX to TX and drives `Start_Send_Cmd`, which does not start the current receive-triggered transmitter. No simulations were requested or run, and these static checks do not establish hardware correctness or protocol compliance.
