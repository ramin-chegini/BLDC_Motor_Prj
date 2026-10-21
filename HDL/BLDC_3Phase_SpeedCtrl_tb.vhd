--------------------------------------------------------------------------------
-- Company: 
-- Engineer:
--
-- Create Date:   18:45:12 01/30/2023
-- Design Name:   
-- Module Name:   D:/BLDC_Motor_HDL/HDL/BLDC_3Phase_SpeedCtrl_tb.vhd
-- Project Name:  BLDC_Motor
-- Target Device:  
-- Tool versions:  
-- Description:   
-- 
-- VHDL Test Bench Created by ISE for module: BLDC_3Phase_SpeedCtrl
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
 
-- Manual Hall-pattern stimulus for both direction selections. Inputs are
-- inverted inside the DUT before filtering; inspect the internal Hall order
-- when comparing these raw input patterns with the commutation table.
-- This existing bench is for waveform inspection and has no assertions.
ENTITY BLDC_3Phase_SpeedCtrl_tb IS
END BLDC_3Phase_SpeedCtrl_tb;
 
ARCHITECTURE behavior OF BLDC_3Phase_SpeedCtrl_tb IS 
 
    -- Component Declaration for the Unit Under Test (UUT)
 
    COMPONENT BLDC_3Phase_SpeedCtrl
    PORT(
         Clk : IN  std_logic;
         rst : IN  std_logic;
         PRI : IN  std_logic_vector(15 downto 0);
         DutyCycle : IN  std_logic_vector(15 downto 0);
         HallSens1 : IN  std_logic;
         HallSens2 : IN  std_logic;
         HallSens3 : IN  std_logic;
         CW_CCW_Rotation : IN  std_logic;
         PWM_UH_Phase : OUT  std_logic;
         PWM_UL_Phase : OUT  std_logic;
         PWM_VH_Phase : OUT  std_logic;
         PWM_VL_Phase : OUT  std_logic;
         PWM_WH_Phase : OUT  std_logic;
         PWM_WL_Phase : OUT  std_logic
        );
    END COMPONENT;
    

   --Inputs
   signal Clk : std_logic := '0';
   signal rst : std_logic := '0';
   signal PRI : std_logic_vector(15 downto 0) :=x"07D0";		  -- For Exam : PRI = 100uS => 100*1000/50 = 2000
   signal DutyCycle : std_logic_vector(15 downto 0) :=x"03E8";-- For Exam : Duty = 50% => PRI*50/100 = 1000
   signal HallSens1 : std_logic := '0';
   signal HallSens2 : std_logic := '0';
   signal HallSens3 : std_logic := '0';
   signal CW_CCW_Rotation : std_logic := '0';

 	--Outputs
   signal PWM_UH_Phase : std_logic;
   signal PWM_UL_Phase : std_logic;
   signal PWM_VH_Phase : std_logic;
   signal PWM_VL_Phase : std_logic;
   signal PWM_WH_Phase : std_logic;
   signal PWM_WL_Phase : std_logic;

   -- Clock period definitions
   constant Clk_period : time := 50 ns;
 
BEGIN
 
	-- Instantiate the Unit Under Test (UUT)
   uut: BLDC_3Phase_SpeedCtrl PORT MAP (
          Clk => Clk,
          rst => rst,
          PRI => PRI,
          DutyCycle => DutyCycle,
          HallSens1 => HallSens1,
          HallSens2 => HallSens2,
          HallSens3 => HallSens3,
          CW_CCW_Rotation => CW_CCW_Rotation,
          PWM_UH_Phase => PWM_UH_Phase,
          PWM_UL_Phase => PWM_UL_Phase,
          PWM_VH_Phase => PWM_VH_Phase,
          PWM_VL_Phase => PWM_VL_Phase,
          PWM_WH_Phase => PWM_WH_Phase,
          PWM_WL_Phase => PWM_WL_Phase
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
      wait for 100 ns;
		-- CW Mode
		CW_CCW_Rotation <= '0';
		HallSens1 <= '1';		
		HallSens2 <= '0';		
		HallSens3 <= '0';
		wait for 1000000 ns;
		HallSens1 <= '1';		
		HallSens2 <= '0';		
		HallSens3 <= '1';
		wait for 1000000 ns;
		HallSens1 <= '0';		
		HallSens2 <= '0';		
		HallSens3 <= '1';	
		wait for 1000000 ns;
		HallSens1 <= '0';		
		HallSens2 <= '1';		
		HallSens3 <= '1';
		wait for 1000000 ns;
		HallSens1 <= '0';		
		HallSens2 <= '1';		
		HallSens3 <= '0';
		wait for 1000000 ns;
		HallSens1 <= '1';		
		HallSens2 <= '1';		
		HallSens3 <= '0';			
		
      wait for 1000000 ns;
		
		-- CCW Mode
		CW_CCW_Rotation <= '1';
		HallSens1 <= '1';		
		HallSens2 <= '0';		
		HallSens3 <= '0';
		wait for 1000000 ns;
		HallSens1 <= '1';		
		HallSens2 <= '1';		
		HallSens3 <= '0';
		wait for 1000000 ns;
		HallSens1 <= '0';		
		HallSens2 <= '1';		
		HallSens3 <= '0';	
		wait for 1000000 ns;
		HallSens1 <= '0';		
		HallSens2 <= '1';		
		HallSens3 <= '1';
		wait for 1000000 ns;
		HallSens1 <= '0';		
		HallSens2 <= '0';		
		HallSens3 <= '1';
		wait for 1000000 ns;
		HallSens1 <= '1';		
		HallSens2 <= '0';		
		HallSens3 <= '1';	
--      wait for Clk_period*10;

      -- insert stimulus here 

      wait;
   end process;

END;
