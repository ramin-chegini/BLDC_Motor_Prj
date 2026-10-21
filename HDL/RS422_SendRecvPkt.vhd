----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 11/02/2021 09:12:33 AM
-- Design Name: 
-- Module Name: RS422_SendRecvPkt - Behavioral
-- Project Name: 
-- Target Devices: 
-- Tool Versions: 
-- Description: 
-- 
-- Dependencies: 
-- 
-- Revision:
-- Revision 0.01 - File Created
-- Additional Comments:
-- 
----------------------------------------------------------------------------------
-------------------------------------------------------------------------------
--! Use standard library
library ieee;
--! Use logic elements
use ieee.std_logic_1164.all ;
--! This is the library that defines some types and basic arithmetic operations for representing integers in standard ways.
use ieee.std_logic_arith.all ;
--! This library extends the std_logic_arith library to handle std_logic_vector values as unsigned integers.
use ieee.std_logic_unsigned.all ;
--! This package defines supplemental types, subtypes, constants, and functions for the Std_logic_1164 Package.
use ieee.std_logic_misc.all ;
--! This package defines numeric types and arithmetic functions for use with synthesis tools.
use ieee.numeric_std.all;
--! The UNISIM library is used during functional simulation and contains descriptions for all the device primitives, or lowest-level building blocks.
library unisim;
--! Using this declaration, the simulator references the functional models for all device primitives. 
use unisim.vcomponents.all;

-- SERIAL PROTOCOL: this module copies the RS232 packet format described in
-- protocol.pdf pp. 1-5. The PDF explicitly specifies RS232, not RS422.
-- At the defaults the shared UART is 115200 baud, 8N1. Five command bytes:
-- B1 = 1 & mode[4:0] & ID[8:7]; B2 = 0 & ID[6:0];
-- B3 = 0 & data[13:7]; B4 = 0 & data[6:0];
-- B5 = (B1 XOR B2 XOR B3 XOR B4) AND 0x7F (one-based byte numbers).
-- PDF examples: read ID = 84 00 06 09 0B; ID 3 / +10 deg = 88 03 43 0F 47;
-- read current = 8C 03 00 01 0E; program ID 2 = A0 02 25 57 50.
-- Angle data = degree*40 + 8191. Reply B3/B4 hold Data1 and B5/B6 hold
-- Data2 as seven-bit pairs; angle = (data-8191)/40. For a current reply,
-- ampere = (Data2-8191)/40. Angle replies report target/current angles.
-- PDF pp. 4-5 restrict ID programming to the first 15 commands after
-- power-on, define IDs 1..63, and exempt ID programming from replies.
-- PDF p. 2 exempts zero-angle commands too; p. 5 gives a general reply rule.
-- Only B1=0x84 is recognized here; fields are not dispatched to the motor.
-- PDF angle/current commands, ID programming and 0.2 s watchdog are absent.
-- See README.md for the complete protocol and its documented ambiguities.
entity RS422_SendRecvPkt is
  GENERIC(
            clk_freq  :  INTEGER    := 40_000_000;  --frequency of system clock in Hertz
            baud_rate :  INTEGER    := 115_200;      --data link baud rate in bits/second
            os_rate   :  INTEGER    := 16;          --oversampling rate to find center of receive bits (in samples per baud period)
            d_width   :  INTEGER    := 8;           --data bus width
            parity    :  INTEGER    := 0;           --0 for no parity, 1 for parity
            parity_eo :  STD_LOGIC  :='0'          --'0' for even, '1' for odd parity
        );       
    Port 
        ( 
            clk                 : in  STD_LOGIC;
            rst                 : in  STD_LOGIC;
            RE_422              : out STD_LOGIC;
            DE_422              : out STD_LOGIC;
            rx                  : in  STD_LOGIC;
            tx                  : out STD_LOGIC;
            Start_Send_Cmd      : in  std_logic;
            Send_Cmd_Done       : out std_logic;
				RecDataPkt_Done     : out std_logic
        );
end RS422_SendRecvPkt;

architecture Behavioral of RS422_SendRecvPkt is

 signal Send_Cmd_Done_B       : STD_LOGIC;
 signal tx_busy_Prev          : STD_LOGIC;
 signal Start_Send_Cmd_Prev   : STD_LOGIC;
 signal tx_ena_B              : STD_LOGIC:='0';
 signal Tx_index				: STD_LOGIC_VECTOR(3 downto 0):= X"0" ;
 signal tx_ena      			: STD_LOGIC:='0';
 signal tx_data     			: STD_LOGIC_VECTOR(d_width-1 DOWNTO 0);
 signal rx_data     			: STD_LOGIC_VECTOR(d_width-1 DOWNTO 0);
 signal HEADER_BYTE        : STD_LOGIC_VECTOR(d_width-1 DOWNTO 0):=x"00";
 signal FOOTER_BYTE        : STD_LOGIC_VECTOR(d_width-1 DOWNTO 0):=x"00";
 signal CRC_BYTE           : STD_LOGIC_VECTOR(d_width-1 DOWNTO 0):=x"00";
 signal rx_busy     			: STD_LOGIC;
 signal rx_busy_Prev     	: STD_LOGIC;
 signal rx_error    			: STD_LOGIC;
 signal tx_busy     			: STD_LOGIC;
 signal sRecDataPkt_Done   : STD_LOGIC;
 signal CONTROL0         		: STD_LOGIC_VECTOR(35 DOWNTO 0);
 
 type TXBuff	IS ARRAY (0 TO 6) OF STD_LOGIC_VECTOR(7 downto 0); 
 
 -- Fixed read-ID reply copied from protocol.pdf pp. 2/4, including ID=3.
 -- It is not live telemetry or an echo of the received command.
 -- Reply B7 = ((XOR B1..B6) AND 0x7F) OR 0x40; indices here are 0..6.
 signal TXDatabuff : TXBuff := (x"84", x"03", x"00", x"00", x"40", x"11", x"56"); 

-- type TXBuff	IS ARRAY (0 TO 4) OF STD_LOGIC_VECTOR(7 downto 0); 
-- 
-- signal TXDatabuff : TXBuff := (x"84", x"00", x"06", x"09", x"0B"); 
 
 TYPE Module_StateType_Tx is(
                                        Wait_For_Send_Packet,                   
                                        ByteFeed_To_TxBuffer,
                                        Tx_Busy_Flag_Check,
                                        SendDataPkt_Idx,
                                        SendPkt_Finished
                                    );
signal  Module_State_Tx,Module_Next_State_Tx  : Module_StateType_Tx:= Wait_For_Send_Packet; 

 TYPE Module_StateType_Rec is(
                                        idle,                   
                                        WaitFor_RecHeader,
                                        HEADER_BYTE_RDY,
                                        RecDataPkt_Idx,
                                        RecDataPkt,
                                        Packet_CRC_Checked,
                                        RecDataPkt_Finished
                                    );

signal  Module_State_Rec,Module_Next_State_Rec  : Module_StateType_Rec:= idle; 
 
type Memory_5_8 is array (0 to 4) of std_logic_vector(7 downto 0);
signal RXDatabuff				: Memory_5_8  := (others=>((others=>'0')));
signal Rx_index         : integer range 0 to 4;

component uart IS
  GENERIC(
    clk_freq  :  INTEGER    := 40_000_000;  --frequency of system clock in Hertz
    baud_rate :  INTEGER    := 115_200;      --data link baud rate in bits/second
    os_rate   :  INTEGER    := 16;          --oversampling rate to find center of receive bits (in samples per baud period)
    d_width   :  INTEGER    := 8;           --data bus width
    parity    :  INTEGER    := 0;           --0 for no parity, 1 for parity
    parity_eo :  STD_LOGIC  := '0');        --'0' for even, '1' for odd parity
  PORT(
    clk      :  IN   STD_LOGIC;                             --system clock
    reset    :  IN   STD_LOGIC;                             --ascynchronous reset
    tx_ena   :  IN   STD_LOGIC;                             --initiate transmission
    tx_data  :  IN   STD_LOGIC_VECTOR(d_width-1 DOWNTO 0);  --data to transmit
    rx       :  IN   STD_LOGIC;                             --receive pin
    rx_busy  :  OUT  STD_LOGIC;                             --data reception in progress
    rx_error :  OUT  STD_LOGIC;                             --start, parity, or stop bit error detected
    rx_data  :  OUT  STD_LOGIC_VECTOR(d_width-1 DOWNTO 0);  --data received
    tx_busy  :  OUT  STD_LOGIC;                             --transmission in progress
    tx       :  OUT  STD_LOGIC);                            --transmit pin
END component;

begin

-- Fixed transceiver controls; no turnaround sequencing. If the board uses
-- an active-low /RE, these levels enable both receive and transmit paths.
-- The actual control polarity and duplex wiring depend on the board.
RE_422 <= '0';
DE_422 <= '1'; 

-- TX starts from the internal receive-complete rising edge, not from the
-- exposed Start_Send_Cmd input. No queue preserves requests during TX.
MGMT_SendPkt_SYNC_PROC : process (clk,rst,Start_Send_Cmd,tx_busy,sRecDataPkt_Done) 
begin
    if (rst = '1') then
        Module_State_Tx             <= Wait_For_Send_Packet; 
        Tx_index                    <= (others=>'0'); 
        tx_ena                      <='0';
        Start_Send_Cmd_Prev         <='0';
        Send_Cmd_Done               <='0';
    else 
        if rising_edge(clk) then  
            Module_State_Tx         <= Module_Next_State_Tx; 
--            Start_Send_Cmd_Prev     <= Start_Send_Cmd; 
            Start_Send_Cmd_Prev     <= sRecDataPkt_Done; 
            tx_ena                  <= tx_ena_B;
            tx_busy_Prev            <= tx_busy;
            Send_Cmd_Done           <= Send_Cmd_Done_B;
            
            if(Module_State_Tx = Wait_For_Send_Packet) then
                Tx_index       <= (others=>'0'); 
            elsif(Module_State_Tx = ByteFeed_To_TxBuffer) then
					tx_data <= TXDatabuff(conv_integer(Tx_index));
            elsif(Module_State_Tx = SendDataPkt_Idx) then
                Tx_index <= Tx_index + 1;                            	
            end if;  
        end if;
   end if; 
end process;  

MGMT_SendPkt_SYNC_DECODE : process (Module_State_Tx)
begin
    case (Module_State_Tx) is 	 
        when Wait_For_Send_Packet =>
            tx_ena_B        <= '0'; 
            Send_Cmd_Done_B <= '0';            
        when ByteFeed_To_TxBuffer => 
            tx_ena_B        <= '1';
            Send_Cmd_Done_B <= '0';             
        when Tx_Busy_Flag_Check => 
            tx_ena_B        <= '0';
            Send_Cmd_Done_B <= '0'; 
        when SendDataPkt_Idx => 
            tx_ena_B        <= '0';
            Send_Cmd_Done_B <= '0'; 
        when SendPkt_Finished => 
            tx_ena_B        <= '0'; 
            Send_Cmd_Done_B <= '1';                                                                                     
    end case; 
end process;

--MGMT_SendPkt_SYNC_NEXT_STATE_DECODE : process (Module_State_Tx,Start_Send_Cmd,Start_Send_Cmd_Prev,tx_busy,tx_busy_Prev,Tx_index)
MGMT_SendPkt_SYNC_NEXT_STATE_DECODE : process (Module_State_Tx,sRecDataPkt_Done,Start_Send_Cmd_Prev,tx_busy,tx_busy_Prev,Tx_index)
begin
 
	Module_Next_State_Tx <= Module_State_Tx; 
	 
	case (Module_State_Tx) is 
        when Wait_For_Send_Packet => 
--            if(Start_Send_Cmd_Prev = '0' and Start_Send_Cmd = '1') then
            if(Start_Send_Cmd_Prev = '0' and sRecDataPkt_Done = '1') then
                Module_Next_State_Tx <= ByteFeed_To_TxBuffer;
            end if;
        when ByteFeed_To_TxBuffer =>
            Module_Next_State_Tx <= Tx_Busy_Flag_Check;
        when Tx_Busy_Flag_Check =>
            if(tx_busy_Prev = '1' and tx_busy = '0' ) then
                Module_Next_State_Tx <= SendDataPkt_Idx;        
            end if;
        when SendDataPkt_Idx =>
            if (Tx_index < 6 ) then 
--            if (Tx_index < 4 ) then 
                Module_Next_State_Tx <= ByteFeed_To_TxBuffer;
            else
                Module_Next_State_Tx <= SendPkt_Finished;   
            end if;
        when SendPkt_Finished =>
            Module_Next_State_Tx <= Wait_For_Send_Packet;         
	end case; 
end process; 

-- Active-low external completion; the internal flag is held until the
-- next RecDataPkt_Idx state clears it, rather than pulsed for one clock.
RecDataPkt_Done <= not sRecDataPkt_Done;

-- Buffer indices 0..4 map to PDF command bytes 1..5. UART completion is
-- rx_busy falling, with rx_error low. No receive timeout is implemented.
MGMT_RecPkt_SYNC_PROC : process (clk,rst,rx_busy,rx_error,rx_data) 
begin
    if (rst = '1') then
		Module_State_Rec <= idle;
		RXDatabuff           <=(others=>((others=>'0'))); 
	   Rx_index         <= 0; 		
	   rx_busy_Prev     <= '0'; 
		sRecDataPkt_Done <= '0';		
    else 
        if rising_edge(clk) then  
            Module_State_Rec <= Module_Next_State_Rec; 
            rx_busy_Prev     <= rx_busy; 
            
            if(Module_State_Rec = idle) then
					Rx_index  				<= 0;
					RXDatabuff    			<=(others=>((others=>'0'))); 					
					HEADER_BYTE 			<=(others=>'0'); 					
            elsif(Module_State_Rec = WaitFor_RecHeader) then
					if(rx_busy = '0') then
						RXDatabuff(Rx_index) <= rx_data;
						HEADER_BYTE      		<= rx_data;
					end if;
            elsif(Module_State_Rec = RecDataPkt_Idx) then
					sRecDataPkt_Done <= '0';
					if(rx_busy_Prev = '0' and rx_busy = '1') then
						Rx_index <= Rx_index + 1;
					end if;
            elsif(Module_State_Rec = RecDataPkt) then
					if(rx_error = '0' and rx_busy = '0') then
						RXDatabuff(Rx_index) <= rx_data ;
					end if;
			   -- PDF p. 1 XOR checksum. CRC_BYTE is assigned on this edge,
			   -- while next-state logic in the same state can use its old
			   -- value. Separate calculate/compare timing is needed for a fix.
			   elsif(Module_State_Rec = Packet_CRC_Checked) then
					CRC_BYTE <= (RXDatabuff(0) XOR RXDatabuff(1) XOR RXDatabuff(2) XOR RXDatabuff(3)) AND (x"7F");
			   elsif(Module_State_Rec = RecDataPkt_Finished) then
					sRecDataPkt_Done  	<= '1';
            end if;  
        end if;
   end if; 
end process;  

MGMT_RecPkt_SYNC_NEXT_STATE_DECODE : process (Module_State_Rec,rx_busy,rx_busy_Prev,rx_error,HEADER_BYTE,FOOTER_BYTE,Rx_index,CRC_BYTE,RXDatabuff)
begin
 
	Module_Next_State_Rec <= Module_State_Rec; 
	 
	case (Module_State_Rec) is 
		when idle =>
			if(rx_error = '0' and rx_busy = '1') then
				Module_Next_State_Rec <= WaitFor_RecHeader;
			end if;
		when WaitFor_RecHeader =>
			if(rx_busy = '0') then
				Module_Next_State_Rec <= HEADER_BYTE_RDY;
			end if;
		-- PDF B1 also encodes mode and upper ID bits. Exact 0x84 matching
		-- rejects the PDF's angle (0x88) and current (0x8C) examples.
		when HEADER_BYTE_RDY =>
			if(HEADER_BYTE = x"84") then
				Module_Next_State_Rec <= RecDataPkt_Idx;
			else
				Module_Next_State_Rec <= idle;
			end if;
		when RecDataPkt_Idx =>
			if(rx_busy_Prev = '0' and rx_busy = '1') then
				Module_Next_State_Rec <= RecDataPkt;
			end if;
		when RecDataPkt =>
			if(rx_error = '0' and rx_busy = '0') then
				if(Rx_index < 4) then
					Module_Next_State_Rec <= RecDataPkt_Idx;
				else
					Module_Next_State_Rec <= Packet_CRC_Checked;
				end if;
			end if;
		when Packet_CRC_Checked =>
			if(CRC_BYTE = RXDatabuff(4)) then
				Module_Next_State_Rec <= RecDataPkt_Finished;
			else	
				Module_Next_State_Rec <= idle;
			end if;
		when RecDataPkt_Finished =>
			Module_Next_State_Rec <= idle;		
	end case; 
end process; 


Inst_uart : uart
     generic map (
        clk_freq        => clk_freq,
        baud_rate       => baud_rate,
        os_rate         => os_rate,
        d_width         => d_width,
        parity          => parity,
        parity_eo       => parity_eo
     )
  PORT MAP (
                clk         => clk,
                reset       => rst,
                tx_ena      => tx_ena,
                tx_data     => tx_data,
                rx          => rx,
                rx_busy     => rx_busy,
                rx_error    => rx_error,
                rx_data     => rx_data,
                tx_busy     => tx_busy,
                tx          => tx
            );

end Behavioral;
