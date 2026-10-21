----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 11/02/2021 09:12:33 AM
-- Design Name: 
-- Module Name: RS232_SendRecvPkt - Behavioral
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

-- SERIAL PROTOCOL: protocol.pdf pp. 1-5; byte numbers below are one-based.
-- RS232 uses 115200 baud, 8N1. A command contains five bytes:
-- B1 = 1 & mode[4:0] & ID[8:7]; B2 = 0 & ID[6:0];
-- B3 = 0 & data[13:7]; B4 = 0 & data[6:0];
-- B5 = (B1 XOR B2 XOR B3 XOR B4) AND 0x7F (an XOR checksum).
-- PDF p. 2 read-ID request: 84 00 06 09 0B.
-- PDF pp. 2-4 angle request: 88 03 43 0F 47 sets ID 3 to +10 deg.
-- Encode data = degree*40 + 8191; decode degree = (data-8191)/40.
-- A seven-byte reply packs B3/B4 as Data1 and B5/B6 as Data2, using
-- two seven-bit groups per value. For angle replies these are commanded
-- and current angles. For current replies, ampere = (Data2-8191)/40.
-- PDF pp. 4-5: 8C 03 00 01 0E reads current; A0 02 25 57 50 sets ID 2.
-- ID programming has no reply and is restricted to the first 15 commands
-- after power-on; operational IDs are 1..63. PDF p. 2 also states that
-- zero-angle commands have no reply, despite p. 5's general reply rule.
-- This implementation only recognizes B1=0x84; it does not decode mode,
-- device ID, angle, current, ID programming, or the PDF's 0.2 s watchdog.
-- See README.md for the full PDF transcription and implementation gaps.
entity RS232_SendRecvPkt is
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
            clk                 : in STD_LOGIC;
            rst                 : in STD_LOGIC;
            rx                  : in STD_LOGIC;
            tx                  : out STD_LOGIC;
            Start_Send_Cmd      : in std_logic;
            Send_Cmd_Done       : out std_logic;
            RecDataPkt_Done     : out std_logic
        );
end RS232_SendRecvPkt;

architecture Behavioral of RS232_SendRecvPkt is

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
 
 -- PDF pp. 2/4 read-ID response example, replayed unchanged for every
 -- accepted request; byte 2 is the example ID=3, not a live device ID.
 -- Seven-byte response checksum: ((XOR B1..B6) AND 0x7F) OR 0x40.
 -- The response is not built from RXDatabuff or ADC/motor measurements.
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
signal TRIG1 : STD_LOGIC_VECTOR(1 DOWNTO 0);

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


--component RxTx_SendRecvPkt_ILA
--  PORT (
--    CONTROL : INOUT STD_LOGIC_VECTOR(35 DOWNTO 0);
--    CLK : IN STD_LOGIC;
--    TRIG0 : IN STD_LOGIC_VECTOR(7 DOWNTO 0);
--    TRIG1 : IN STD_LOGIC_VECTOR(1 DOWNTO 0));
--
--end component;
--
--component RxTx_SendRecvPkt_ICON
--  PORT (
--		CONTROL0 : INOUT STD_LOGIC_VECTOR(35 DOWNTO 0)
--	 );
--end component;

begin
--TRIG1 <= rx_busy&rx_error;
--Inst_RxTx_SendRecvPkt_ILA : RxTx_SendRecvPkt_ILA
--  port map (
--    CONTROL => CONTROL0,
--    CLK => clk,
--    TRIG0 => rx_data,
--    TRIG1 => TRIG1
--	 );
--
--Inst_RxTx_SendRecvPkt_ICON : RxTx_SendRecvPkt_ICON
--  port map (
--    CONTROL0 => CONTROL0
--	 );	

-- The active trigger is a rising edge of sRecDataPkt_Done. Despite its
-- name and top-level VIO connection, Start_Send_Cmd is not used to start TX.
-- Requests arriving while TX is busy are not queued for a later reply.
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

-- External completion is active-low. The internal flag stays high after
-- completion until RecDataPkt_Idx clears it; this is not a one-cycle pulse.
RecDataPkt_Done <= not sRecDataPkt_Done;

-- RX buffer indices 0..4 correspond to PDF bytes 1..5. rx_busy rises at
-- UART start detection; data is captured after it falls with rx_error=0.
-- There is no packet timeout or explicit recovery from a mid-packet error.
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
			   -- PDF p. 1: mask off bit 7 after XOR; no polynomial CRC.
			   -- CRC_BYTE is registered here but also tested in this state by
			   -- next-state logic. On entry that logic sees the previous CRC;
			   -- checksum calculation and comparison need separate timing.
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
		-- PDF B1 is a mode/ID field, not a constant header. This exact
		-- comparison excludes angle (0x88) and current (0x8C) commands.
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
