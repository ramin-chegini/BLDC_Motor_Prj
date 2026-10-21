--------------------------------------------------------------------------------
-- Company: 
-- Engineer:
--
-- Create Date:   18:12:37 01/13/2023
-- Design Name:   
-- Module Name:   D:/BL/BLDC_Motor_HDL/HDL/RS232_SendRecvPkt_tb.vhd
-- Project Name:  BLDC_Motor
-- Target Device:  
-- Tool versions:  
-- Description:   
-- 
-- VHDL Test Bench Created by ISE for module: RS232_SendRecvPkt
-- 
-- Dependencies:
-- 
-- Revision:
-- Revision 0.01 - File Created
-- Additional Comments:
--
-- Notes: 
-- This testbench has been automatically generated using types std_logic and
-- std_logic_vector for the ports of the unit under test.  Xilinx recommends
-- that these types always be used for the top-level I/O of a design in order
-- to guarantee that the testbench will bind correctly to the post-implementation 
-- simulation model.
--------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use ieee.numeric_std.all;
use STD.textio.all;
use ieee.std_logic_arith.all;
use ieee.std_logic_unsigned.all;
Library UNISIM;
use UNISIM.vcomponents.all;
 
-- Legacy manual waveform bench: RX is looped to TX and the stimulus drives
-- Start_Send_Cmd. Current RTL instead waits for a received valid packet, so
-- this bench does not independently initiate a protocol transaction.
-- No assertions check the five-byte request or seven-byte reply format.
ENTITY RS232_SendRecvPkt_tb IS
END RS232_SendRecvPkt_tb;
 
ARCHITECTURE behavior OF RS232_SendRecvPkt_tb IS 
 
    -- Component Declaration for the Unit Under Test (UUT)
 
    COMPONENT RS232_SendRecvPkt
    PORT(
         clk 					: IN  std_logic;
         rst 					: IN  std_logic;
         rx 					: IN  std_logic;
         tx 					: OUT std_logic;
         Start_Send_Cmd 	: IN  std_logic;
         Send_Cmd_Done 		: OUT std_logic;
         RecDataPkt_Done   : OUT std_logic
        );
    END COMPONENT;
    

   --Inputs
   signal clk : std_logic := '0';
   signal rst : std_logic := '0';
   signal rx : std_logic := '0';
   signal Start_Send_Cmd : std_logic := '0';
   signal RecDataPkt_Done : std_logic := '0';

 	--Outputs
   signal tx : std_logic;
   signal Send_Cmd_Done : std_logic;

	signal Delay_Counter : std_logic_vector(15 downto 0):=x"0000"; 

	TYPE Module_StateType is(
                                        S0,                   
                                        S1,           
                                        S2,   
                                        S3   
                                    );
	signal  Module_State_tb   	: Module_StateType:= S0; 

   -- Clock period definitions
   constant clk_period : time := 25 ns;
 
BEGIN
 
	-- Instantiate the Unit Under Test (UUT)
   uut: RS232_SendRecvPkt PORT MAP (
          clk 					=> clk,
          rst 					=> rst,
--          rx 					=> rx,
          rx 					=> tx,
          tx 					=> tx,
          Start_Send_Cmd 	=> Start_Send_Cmd,
          Send_Cmd_Done 	=> Send_Cmd_Done,
          RecDataPkt_Done 	=> RecDataPkt_Done
        );

   -- Clock process definitions
   clk_process :process
   begin
		clk <= '0';
		wait for clk_period/2;
		clk <= '1';
		wait for clk_period/2;
   end process;
 
 
process(clk)
begin
    if(rising_edge(clk))  then
    
        case (Module_State_tb) is 
            when S0 =>
                rst <= '1'; 
                Module_State_tb <= S1;
            when S1 =>
                rst <= '0'; 
                Module_State_tb <= S2;
                Delay_Counter <= (others=>'0');            
            when S2 =>
                Start_Send_Cmd <= '1'; 
                if(Send_Cmd_Done = '1') then
                    Module_State_tb <= S3; 
                end if;
            when S3 =>
                Start_Send_Cmd <= '0'; 
                Delay_Counter <= Delay_Counter + 1;
                if(Delay_Counter = x"FFFA") then
                    Module_State_tb <= S1; 
                end if;
        end case;
            
    end if;
end process;

   -- Stimulus process
--   stim_proc: process
--   begin		
--      -- hold reset state for 100 ns.
--      wait for 100 ns;	
--
--      wait for clk_period*10;
--
--      -- insert stimulus here 
--
--      wait;
--   end process;

END;
