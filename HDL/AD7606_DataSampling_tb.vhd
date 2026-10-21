--------------------------------------------------------------------------------
-- Company: 
-- Engineer:
--
-- Create Date:   15:59:18 01/13/2023
-- Design Name:   
-- Module Name:   D:/BL/BLDC_Motor_HDL/HDL/AD7606_DataSampling_tb.vhd
-- Project Name:  BLDC_Motor
-- Target Device:  
-- Tool versions:  
-- Description:   
-- 
-- VHDL Test Bench Created by ISE for module: AD7606_DataSampling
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
 
-- Manual ADC peripheral stimulus: BUSY/FRSTDATA handshakes and the parallel
-- sample sequence AAAA, BBBB, CCCC, DDDD. This is not a device timing model
-- and has no assertions proving sample correctness or timeout behavior.
ENTITY AD7606_DataSampling_tb IS
END AD7606_DataSampling_tb;
 
ARCHITECTURE behavior OF AD7606_DataSampling_tb IS 
 
    -- Component Declaration for the Unit Under Test (UUT)
 
    COMPONENT AD7606_DataSampling
    PORT(
         Clk_100MHz 		: IN  std_logic;
         rst 				: IN  std_logic;
         AD_OS 			: OUT  std_logic_vector(2 downto 0);
         AD_CONVST_A 	: OUT  std_logic;
         AD_CONVST_B 	: OUT  std_logic;
         AD_RESET 		: OUT  std_logic;
         AD_RD_SCLK 		: OUT  std_logic;
         AD_CS 			: OUT  std_logic;
         AD_BUSY 			: IN  std_logic;
         AD_FRSTDATA 	: IN  std_logic;
         ADC_DB 			: IN  std_logic_vector(15 downto 0)
        );
    END COMPONENT;
    

   --Inputs
   signal Clk_100MHz : std_logic := '0';
   signal rst : std_logic := '0';
   signal AD_BUSY : std_logic := '0';
   signal AD_FRSTDATA : std_logic := '0';
   signal ADC_DB : std_logic_vector(15 downto 0) := (others => '0');

 	--Outputs
   signal AD_OS : std_logic_vector(2 downto 0);
   signal AD_CONVST_A : std_logic;
   signal AD_CONVST_B : std_logic;
   signal AD_CONVST_B_Prev : std_logic;
   signal AD_RESET : std_logic;
   signal AD_RD_SCLK : std_logic;
   signal AD_CS : std_logic;
	
	
   signal AD_RD_SCLK_Prev : std_logic;

	signal      Delay_Counter       :  std_logic_vector(7 downto 0):=x"00"; 

TYPE Module_StateType is(
                                        S0,                   
                                        S1,           
                                        S2,   
                                        S3,   
                                        S4,   
                                        S5,  
                                        S6,  
                                        S7 
                                    );
signal  Module_State_tb   	: Module_StateType:= S0; 


   -- Clock period definitions
   constant Clk_100MHz_period : time := 50 ns;
--   constant AD_RD_SCLK_period : time := 25 ns;
 
BEGIN
 
	-- Instantiate the Unit Under Test (UUT)
   uut: AD7606_DataSampling PORT MAP (
          Clk_100MHz 	=> Clk_100MHz,
          rst 				=> rst,
          AD_OS 			=> AD_OS,
          AD_CONVST_A 	=> AD_CONVST_A,
          AD_CONVST_B 	=> AD_CONVST_B,
          AD_RESET 		=> AD_RESET,
          AD_RD_SCLK 	=> AD_RD_SCLK,
          AD_CS 			=> AD_CS,
          AD_BUSY 		=> AD_BUSY,
          AD_FRSTDATA 	=> AD_FRSTDATA,
          ADC_DB 			=> ADC_DB
        );

   -- Clock process definitions
   Clk_100MHz_process :process
   begin
		Clk_100MHz <= '0';
		wait for Clk_100MHz_period/2;
		Clk_100MHz <= '1';
		wait for Clk_100MHz_period/2;
   end process;
 
--   AD_RD_SCLK_process :process
--   begin
--		AD_RD_SCLK <= '0';
--		wait for AD_RD_SCLK_period/2;
--		AD_RD_SCLK <= '1';
--		wait for AD_RD_SCLK_period/2;
--   end process;
 

   -- Stimulus process
--   stim_proc: process
--   begin		
--      -- hold reset state for 100 ns.
--      wait for 100 ns;	
--
--      wait for Clk_100MHz_period*10;
--
--      -- insert stimulus here 
--
--      wait;
--    end process;


process(Clk_100MHz)
begin
    if(rising_edge(Clk_100MHz))  then
		AD_RD_SCLK_Prev <= AD_RD_SCLK;
		AD_CONVST_B_Prev <= AD_CONVST_B;
        case (Module_State_tb) is 
            when S0 =>
                rst <= '1'; 
                Module_State_tb <= S1;
            when S1 =>
                rst <= '0'; 
                Module_State_tb <= S2;
                Delay_Counter <= (others=>'0');            
            when S2 =>
					if(AD_CONVST_B_Prev = '0' and AD_CONVST_B = '1') then
						Module_State_tb 	<= S3;
						AD_BUSY				<='1';							  
					end if;
            when S3 =>
                Delay_Counter <= Delay_Counter + 1;
                if(Delay_Counter = x"25") then  -- Delay after 2uSEC
                    Module_State_tb <= S4; 
						  AD_BUSY			<='0';
                end if;
            when S4 =>
					Delay_Counter <= (others=>'0');    
					if (AD_RD_SCLK_Prev = '1' and AD_RD_SCLK = '0') then
						AD_FRSTDATA <= '1';
						ADC_DB <= x"AAAA";
						Module_State_tb <= S5; 
					end if;
            when S5 =>
					AD_FRSTDATA <= '0';
					if (AD_RD_SCLK_Prev = '0' and AD_RD_SCLK = '1') then
						ADC_DB <= x"BBBB";
						Module_State_tb <= S6; 
					end if;
            when S6 =>
					if (AD_RD_SCLK_Prev = '0' and AD_RD_SCLK = '1') then
						ADC_DB <= x"CCCC";
						Module_State_tb <= S7; 
					end if;
            when S7 =>
					if (AD_RD_SCLK_Prev = '0' and AD_RD_SCLK = '1') then
						ADC_DB <= x"DDDD";
						Module_State_tb <= S2; 
					end if;						
        end case;
            
    end if;
end process;


END;
