--------------------------------------------------------------------------------
-- Company: 
-- Engineer:
--
-- Create Date:   12:25:42 01/27/2023
-- Design Name:   
-- Module Name:   D:/BLDC_Motor_HDL/HDL/PWM_Generator_tb.vhd
-- Project Name:  BLDC_Motor
-- Target Device:  
-- Tool versions:  
-- Description:   
-- 
-- VHDL Test Bench Created by ISE for module: PWM_Generator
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
LIBRARY ieee;
USE ieee.std_logic_1164.ALL;
 
-- Uncomment the following library declaration if using
-- arithmetic functions with Signed or Unsigned values
--USE ieee.numeric_std.ALL;
 
-- Manual waveform stimulus at 20 MHz for nominal 10 kHz / 50% PWM.
-- This existing bench has no assertions for pulse width or boundary cases.
ENTITY PWM_Generator_tb IS
END PWM_Generator_tb;
 
ARCHITECTURE behavior OF PWM_Generator_tb IS 
 
    -- Component Declaration for the Unit Under Test (UUT)
 
    COMPONENT PWM_Generator
    PORT(
         Clk : IN  std_logic;
         rst : IN  std_logic;
			Mode: in  STD_LOGIC_VECTOR(1 Downto 0); -- 00--> Out=0 , 01--> Out=1 ,10--> Out=PWM
         PRI : IN  std_logic_vector(15 downto 0);
         DutyCycle : IN  std_logic_vector(15 downto 0);
         PWM_OUT : OUT  std_logic
        );
    END COMPONENT;
    

   --Inputs
   signal Clk : std_logic := '0';
   signal rst : std_logic := '0';
   signal PRI : std_logic_vector(15 downto 0) :=x"07D0";		  -- For Exam : PRI = 100uS => 100*1000/50 = 2000
   signal DutyCycle : std_logic_vector(15 downto 0) :=x"03E8";-- For Exam : Duty = 50% => PRI*50/100 = 1000
   signal Mode     : STD_LOGIC_VECTOR(1 Downto 0):="10";
 	--Outputs
   signal PWM_OUT : std_logic;

   -- Clock period definitions
   constant Clk_period : time := 50 ns;
 
BEGIN
 
	-- Instantiate the Unit Under Test (UUT)
   uut: PWM_Generator PORT MAP (
          Clk => Clk,
          rst => rst,
          Mode => Mode,
          PRI => PRI,
          DutyCycle => DutyCycle,
          PWM_OUT => PWM_OUT
        );

   -- Clock process definitions
   Clk_process :process
   begin
		Clk <= '0';
		wait for Clk_period/2;
		Clk <= '1';
		wait for Clk_period/2;
   end process;
 

   -- Stimulus process
   stim_proc: process
   begin		
      -- hold reset state for 100 ns.
		rst <= '1';
      wait for 100 ns;	
		rst <= '0';
      wait for Clk_period*10;

      -- insert stimulus here 

      wait;
   end process;

END;
