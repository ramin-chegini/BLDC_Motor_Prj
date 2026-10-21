----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date:    10:39:43 01/05/2023 
-- Design Name: 
-- Module Name:    PWM_Generator - Behavioral 
-- Project Name: 
-- Target Devices: 
-- Tool versions: 
-- Description: 
--
-- Dependencies: 
--
-- Revision: 
-- Revision 0.01 - File Created
-- Additional Comments: 
--
----------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all ;
use ieee.std_logic_arith.all ;
use ieee.std_logic_unsigned.all ;
use ieee.std_logic_misc.all ;

-- PRI and DutyCycle are clock counts, not time or percent values. At the
-- top-level 20 MHz clock, 2000 counts represent 100 us and 1000 represent 50%.
-- Mode 00 forces low, 01 forces high, 10 selects PWM; 11 also forces low.
entity PWM_Generator is
    Port 
	 ( 
		Clk 			      : in  STD_LOGIC;  
		rst      			: in  STD_LOGIC;
		Mode              : in  STD_LOGIC_VECTOR(1 Downto 0); -- 00--> Out=0 , 01--> Out=1 ,10--> Out=PWM
		PRI               : in  STD_LOGIC_VECTOR(15 Downto 0); -- For Exam : PRI = 100uS => 100*1000/50 = 2000
		DutyCycle         : in  STD_LOGIC_VECTOR(15 Downto 0); -- For Exam : Duty = 50% => PRI*50/100 = 1000
		PWM_OUT           : out STD_LOGIC
	 );
end PWM_Generator;

architecture Behavioral of PWM_Generator is

signal Timer    : STD_LOGIC_VECTOR (15 downto 0):=(others=>'0');
signal sPWM_OUT : STD_LOGIC := '0';
signal Mode_D   : STD_LOGIC_VECTOR (1 downto 0):=(others=>'0');

begin

PWM_OUT <= '0' 		when Mode = "00" else
			  '1' 		when Mode = "01" else
			  sPWM_OUT 	when Mode = "10" else
			  '0';

MGMT_SYNC_PROC : process (Clk,rst) 
begin
	if(rst = '1') then
		Timer 	<= (others=>'0');
		sPWM_OUT <= '0';
		Mode_D   <= (others=>'0');
	else 
		if rising_edge(Clk) then
			Mode_D <= Mode;
			-- Restart the phase counter when the commutation mode changes.
			-- sPWM_OUT retains its previous value on this restart edge.
			if(Mode_D /= Mode) then
				Timer <= (others=>'0');
			else	
				Timer <= Timer + '1';
				-- Terminal-count branch resets Timer but holds sPWM_OUT for
				-- that edge. There is no guard for PRI=0 or DutyCycle>PRI.
				if(Timer < PRI -1) then
					sPWM_OUT <= '0';
					if(Timer < DutyCycle) then
						sPWM_OUT <= '1';
					end if;
				else
					Timer <= (others=>'0');
				end if; 
			end if; 
		end if; 
	end if; 
end process;  
	 
end Behavioral;

