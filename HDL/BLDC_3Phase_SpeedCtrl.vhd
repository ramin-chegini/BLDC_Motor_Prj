----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date:    10:39:43 01/05/2023 
-- Design Name: 
-- Module Name:    BLDC_3Phase_SpeedCtrl - Behavioral 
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

-- Six-step Hall commutation with PWM on the sourcing high-side switch and
-- constant enable on the sinking low-side switch. This block implements
-- commutation/duty control; it has no measured-RPM feedback or speed loop.
-- Actual direction selection is 0=CW and 1=CCW in the process below.
entity BLDC_3Phase_SpeedCtrl is
    Port 
	 ( 
		Clk 			      : in  STD_LOGIC;  
		rst      			: in  STD_LOGIC;
		PRI               : in  STD_LOGIC_VECTOR(15 Downto 0); -- For Exam : PRI = 100uS => 100*1000/50 = 2000
		DutyCycle         : in  STD_LOGIC_VECTOR(15 Downto 0); -- For Exam : Duty = 50% => PRI*50/100 = 1000
		HallSens1         : in  STD_LOGIC; -- input voltage = 5v output 0v thus not HallSens1
		HallSens2         : in  STD_LOGIC; -- input voltage = 5v output 0v thus not HallSens2
		HallSens3         : in  STD_LOGIC; -- input voltage = 5v output 0v thus not HallSens3
		CW_CCW_Rotation   : in  STD_LOGIC; -- 0 => CW and 1 => CCW
		PWM_UH_Phase      : out STD_LOGIC;
		PWM_UL_Phase      : out STD_LOGIC;
		PWM_VH_Phase      : out STD_LOGIC;
		PWM_VL_Phase      : out STD_LOGIC;
		PWM_WH_Phase      : out STD_LOGIC;
		PWM_WL_Phase      : out STD_LOGIC
	 );
end BLDC_3Phase_SpeedCtrl;

architecture Behavioral of BLDC_3Phase_SpeedCtrl is

signal HallSens1_Db 		: STD_LOGIC :='0';
signal HallSens2_Db 		: STD_LOGIC :='0';
signal HallSens3_Db 		: STD_LOGIC :='0';
signal sPWM_UH_Phase		: STD_LOGIC :='0';
signal sPWM_UL_Phase		: STD_LOGIC :='0';
signal sPWM_VH_Phase		: STD_LOGIC :='0';
signal sPWM_VL_Phase		: STD_LOGIC :='0';
signal sPWM_WH_Phase		: STD_LOGIC :='0';
signal sPWM_WL_Phase		: STD_LOGIC :='0';
signal HallSens_State 	: STD_LOGIC_VECTOR(2 Downto 0):=(others=>'0');
signal ModeUH_Phase 		: STD_LOGIC_VECTOR(1 Downto 0):=(others=>'0');
signal ModeVH_Phase 		: STD_LOGIC_VECTOR(1 Downto 0):=(others=>'0');
signal ModeWH_Phase 		: STD_LOGIC_VECTOR(1 Downto 0):=(others=>'0');
signal ModeUL_Phase 		: STD_LOGIC_VECTOR(1 Downto 0):=(others=>'0');
signal ModeVL_Phase 		: STD_LOGIC_VECTOR(1 Downto 0):=(others=>'0');
signal ModeWL_Phase 		: STD_LOGIC_VECTOR(1 Downto 0):=(others=>'0');


component PWM_Generator IS
  PORT(
		Clk 			      : in  STD_LOGIC;  
		rst      			: in  STD_LOGIC;
		Mode              : in  STD_LOGIC_VECTOR(1 Downto 0); -- 00--> Out=0 , 01--> Out=1 ,10--> Out=PWM
		PRI               : in  STD_LOGIC_VECTOR(15 Downto 0); -- For Exam : PRI = 100uS => 100*1000/50 = 2000
		DutyCycle         : in  STD_LOGIC_VECTOR(15 Downto 0); -- For Exam : Duty = 50% => PRI*50/100 = 1000
		PWM_OUT           : out STD_LOGIC
	 );                           
END component;

component DebounceRiseTime IS
    port 
        ( 
			Clk  : in std_logic;
			rst  : in std_logic;
			din  : in std_logic;
			dout : out std_logic
        );
END component;

begin

Inst_PWM_UH_Phase : PWM_Generator

  PORT MAP (
                Clk       => Clk,
                rst       => rst,
                Mode      => ModeUH_Phase,
                PRI       => PRI,       -- For Exam : PRI = 100uS => 100*1000/50 = 2000
                DutyCycle => DutyCycle, -- For Exam : Duty = 50% => PRI*50/100 = 1000
                PWM_OUT   => sPWM_UH_Phase
            );
				
Inst_PWM_VH_Phase : PWM_Generator

  PORT MAP (
                Clk       => Clk,
                rst       => rst,
					 Mode      => ModeVH_Phase,
                PRI       => PRI,       
                DutyCycle => DutyCycle, 
                PWM_OUT   => sPWM_VH_Phase
            );

Inst_PWM_WH_Phase : PWM_Generator

  PORT MAP (
                Clk       => Clk,
                rst       => rst,
                Mode      => ModeWH_Phase,					 
                PRI       => PRI,       
                DutyCycle => DutyCycle, 
                PWM_OUT   => sPWM_WH_Phase
            );

Inst_PWM_UL_Phase : PWM_Generator

  PORT MAP (
                Clk       => Clk,
                rst       => rst,
                Mode      => ModeUL_Phase,					 
                PRI       => PRI,      
                DutyCycle => DutyCycle, 
                PWM_OUT   => sPWM_UL_Phase
            );

Inst_PWM_VL_Phase : PWM_Generator

  PORT MAP (
                Clk       => Clk,
                rst       => rst,
                Mode      => ModeVL_Phase,					 
                PRI       => PRI,      
                DutyCycle => DutyCycle, 
                PWM_OUT   => sPWM_VL_Phase
            );


Inst_PWM_WL_Phase : PWM_Generator

  PORT MAP (
                Clk       => Clk,
                rst       => rst,
                Mode      => ModeWL_Phase,					 
                PRI       => PRI,       
                DutyCycle => DutyCycle, 
                PWM_OUT   => sPWM_WL_Phase
            );	

-- Board Hall signals are inverted before the stability filters. The table
-- therefore uses filtered, inverted Hall values in H3 & H2 & H1 order.
Inst_DebounceRiseTime_H1 : DebounceRiseTime

  PORT MAP (
				 Clk	=> Clk,
				 rst	=> rst,
				 din	=> not HallSens1,      
				 dout	=> HallSens1_Db
            );
Inst_DebounceRiseTime_H2 : DebounceRiseTime

  PORT MAP (
				 Clk	=> Clk,
				 rst	=> rst,
				 din	=> not HallSens2,      
				 dout	=> HallSens2_Db
            );	
Inst_DebounceRiseTime_H3 : DebounceRiseTime

  PORT MAP (
				 Clk	=> Clk,
				 rst	=> rst,
				 din	=> not HallSens3,      
				 dout	=> HallSens3_Db
            );					

--Commutation Sequence for Clockwise Rotation

--  HS3(C) | HS2(B) | HS1(A) | Q_C_H(W) | Q_C_L(W) | Q_B_H(V) | Q_B_L(V) | Q_A_H(U) | Q_A_L(U)
------------------------------------------------------------------------------------------------
--   0        0        1      |  ON         OFF        OFF        OFF        OFF        ON
--   0        1        0      |  OFF        OFF        OFF        ON         ON         OFF
--   0        1        1      |  ON         OFF        OFF        ON         OFF        OFF
--   1        0        0      |  OFF        ON         ON         OFF        OFF        OFF
--   1        0        1      |  OFF        OFF        ON         OFF        OFF        ON
--   1        1        0      |  OFF        ON         OFF        OFF        ON         OFF
-----------------------------------------------------------------------------------------------
-- Note : For Example if Q_C_H(x) = ON=>PWM apply Q_C_L(x)=ON=>'1'

--Commutation Sequence for Counterclockwise Rotation

--  HS3(C) | HS2(B) | HS1(A) | Q_C_H(W) | Q_C_L(W) | Q_B_H(V) | Q_B_L(V) | Q_A_H(U) | Q_A_L(U)
------------------------------------------------------------------------------------------------
--   0        0        1      |  OFF        ON         OFF        OFF        ON         OFF
--   0        1        0      |  OFF        OFF        ON         OFF        OFF        ON
--   0        1        1      |  OFF        ON         ON         OFF        OFF        OFF
--   1        0        0      |  ON         OFF        OFF        ON         OFF        OFF
--   1        0        1      |  OFF        OFF        OFF        ON         ON         OFF
--   1        1        0      |  ON         OFF        OFF        OFF        OFF        ON
-----------------------------------------------------------------------------------------------

PWM_UH_Phase  <= sPWM_UH_Phase;
PWM_UL_Phase  <= sPWM_UL_Phase;
PWM_VH_Phase  <= sPWM_VH_Phase;
PWM_VL_Phase  <= sPWM_VL_Phase;
PWM_WH_Phase  <= sPWM_WH_Phase;
PWM_WL_Phase  <= sPWM_WL_Phase;

-- HallSens_State is registered; this case reads the preceding clock's
-- filtered state. Invalid 000/111 states select all switches off.
-- No explicit gate dead-time or external fault interlock is implemented.
MGMT_Sequence_CW_CCW_Rotation : process (Clk,rst,CW_CCW_Rotation,HallSens1_Db,HallSens2_Db,HallSens3_Db) 
begin
		if (rst = '1') then
			HallSens_State <= (others=>'0');
			ModeUH_Phase 	<= "00";
			ModeUL_Phase 	<= "00";
			ModeVH_Phase 	<= "00";
			ModeVL_Phase 	<= "00";
			ModeWH_Phase 	<= "00";
			ModeWL_Phase 	<= "00";
		else 
			if rising_edge(clk) then  
			
				HallSens_State <= HallSens3_Db&HallSens2_Db&HallSens1_Db;
				if(CW_CCW_Rotation = '0') then --CW Mode

					case (HallSens_State) is 
						when "001" =>
							ModeUH_Phase <= "00";
							ModeUL_Phase <= "01"; 
							
							ModeVH_Phase <= "00"; 
							ModeVL_Phase <= "00";
							
							ModeWH_Phase <= "10"; --PWM
							ModeWL_Phase <= "00";
							
						when "010" =>
							ModeUH_Phase <= "10"; --PWM
							ModeUL_Phase <= "00";
							
							ModeVH_Phase <= "00"; 
							ModeVL_Phase <= "01";
							
							ModeWH_Phase <= "00";
							ModeWL_Phase <= "00";	
							
						when "011" =>
							ModeUH_Phase <= "00"; 
							ModeUL_Phase <= "00";
							
							ModeVH_Phase <= "00";
							ModeVL_Phase <= "01";
							
							ModeWH_Phase <= "10"; --PWM
							ModeWL_Phase <= "00";
							
						when "100" =>
							ModeUH_Phase <= "00"; 
							ModeUL_Phase <= "00";
							
							ModeVH_Phase <= "10"; --PWM
							ModeVL_Phase <= "00";
							
							ModeWH_Phase <= "00";
							ModeWL_Phase <= "01";
							
						when "101" =>
							ModeUH_Phase <= "00";
							ModeUL_Phase <= "01";
							
							ModeVH_Phase <= "10"; --PWM
							ModeVL_Phase <= "00";
							
							ModeWH_Phase <= "00"; 
							ModeWL_Phase <= "00";
							
						when "110" =>
							ModeUH_Phase <= "10"; --PWM
							ModeUL_Phase <= "00";
							
							ModeVH_Phase <= "00";
							ModeVL_Phase <= "00";
							
							ModeWH_Phase <= "00"; 
							ModeWL_Phase <= "01";
							
						when others =>
							ModeUH_Phase <= "00";
							ModeUL_Phase <= "00";
							
							ModeVH_Phase <= "00";
							ModeVL_Phase <= "00";
							
							ModeWH_Phase <= "00";
							ModeWL_Phase <= "00";
							
					end case;
				else  --CCW Mode
					
					case (HallSens_State) is 
						when "001" =>
							ModeUH_Phase <= "10"; --PWM
							ModeUL_Phase <= "00";
							
							ModeVH_Phase <= "00";
							ModeVL_Phase <= "00";
							
							ModeWH_Phase <= "00";
							ModeWL_Phase <= "01";
							
						when "010" =>
							ModeUH_Phase <= "00"; 
							ModeUL_Phase <= "01";
							
							ModeVH_Phase <= "10"; --PWM
							ModeVL_Phase <= "00";
							
							ModeWH_Phase <= "00";
							ModeWL_Phase <= "00";
							
						when "011" =>
							ModeUH_Phase <= "00";
							ModeUL_Phase <= "00";
							
							ModeVH_Phase <= "10"; --PWM
							ModeVL_Phase <= "00";
							
							ModeWH_Phase <= "00";
							ModeWL_Phase <= "01";
							
						when "100" =>
							ModeUH_Phase <= "00";
							ModeUL_Phase <= "00";
							
							ModeVH_Phase <= "00"; 
							ModeVL_Phase <= "01";
							
							ModeWH_Phase <= "10"; --PWM
							ModeWL_Phase <= "00";
							
						when "101" =>
							ModeUH_Phase <= "10"; --PWM
							ModeUL_Phase <= "00";
							
							ModeVH_Phase <= "00";
							ModeVL_Phase <= "01";
							
							ModeWH_Phase <= "00"; 
							ModeWL_Phase <= "00";
							
						when "110" =>
							ModeUH_Phase <= "00"; -- OFF
							ModeUL_Phase <= "01"; -- ON
							
							ModeVH_Phase <= "00";
							ModeVL_Phase <= "00";
							
							ModeWH_Phase <= "10"; --PWM
							ModeWL_Phase <= "00";
							
						when others =>
							ModeUH_Phase <= "00";
							ModeUL_Phase <= "00";
							
							ModeVH_Phase <= "00";
							ModeVL_Phase <= "00";
							
							ModeWH_Phase <= "00";
							ModeWL_Phase <= "00";
							
					end case;
				end if;				
			end if;
		end if; 
end process;  
	 
end Behavioral;

