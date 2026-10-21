----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date:    10:39:43 01/05/2023 
-- Design Name: 
-- Module Name:    BLDC_HDL_TopM - Behavioral 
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

-- Board integration for Hall commutation, parallel ADC sampling, and two
-- independent serial packet engines. The historical Clk_100MHz name is
-- misleading: Prj/DCM_CLK_40MHz.vhd specifies a 25 ns (40 MHz) input and
-- divides it to 20 MHz for motor/ADC logic. UART logic runs at 40 MHz.
-- Serial packets currently produce a fixed reply; no decoded serial field
-- drives PRI, DutyCycle, CW_CCW_Rotation, or the ADC buffer.
entity BLDC_HDL_TopM is
  GENERIC(
    clk_freq  :  INTEGER    := 40_000_000;  --frequency of system clock in Hertz
--    baud_rate :  INTEGER    := 19_200;      --data link baud rate in bits/second
    baud_rate :  INTEGER    := 115_200;      --data link baud rate in bits/second
    os_rate   :  INTEGER    := 16;          --oversampling rate to find center of receive bits (in samples per baud period)
    d_width   :  INTEGER    := 8;           --data bus width
    parity    :  INTEGER    := 0;           --0 for no parity, 1 for parity
    parity_eo :  STD_LOGIC  := '0');        --'0' for even, '1' for odd parity
    Port 
	 ( 
		Clk_100MHz 			: in  STD_LOGIC; -- 40MHz
		
		FPGA_VL_IN 			: out  STD_LOGIC;
		FPGA_UL_IN 			: out  STD_LOGIC;
		FPGA_WL_IN 			: out  STD_LOGIC;
		FPGA_VH_IN 			: out  STD_LOGIC;
		FPGA_UH_IN 			: out  STD_LOGIC;
		FPGA_WH_IN 			: out  STD_LOGIC;
		
		I2C_SDA_EEPROM   	: out  STD_LOGIC;
		I2C_SCL_EEPROM   	: out  STD_LOGIC;
		
		FPGA_RX232      	: in   STD_LOGIC;
		FPGA_TX232      	: out  STD_LOGIC;
		
		CfgRst      	   : in   STD_LOGIC;
		VH_Monitoring     : out  STD_LOGIC;
		UH_Monitoring     : out  STD_LOGIC;
		
		RX_422            : in   STD_LOGIC;
		RE_422            : out  STD_LOGIC;
		DE_422            : out  STD_LOGIC;
		TX_422            : out  STD_LOGIC;
		
		-- AD7606B-4 I/O Pins
		AD_OS             : out  STD_LOGIC_VECTOR(2 Downto 0);
		AD_CONVST_A       : out  STD_LOGIC;
		AD_CONVST_B       : out  STD_LOGIC;
		AD_RESET          : out  STD_LOGIC;
		AD_RD_SCLK        : out  STD_LOGIC;
		AD_CS             : out  STD_LOGIC;
		AD_BUSY           : in   STD_LOGIC;
		AD_FRSTDATA       : in   STD_LOGIC;
		ADC_DB            : in  STD_LOGIC_VECTOR(15 Downto 0);
		
		HallSens1_FPGA    : in   STD_LOGIC;
		HallSens2_FPGA    : in   STD_LOGIC;
		HallSens3_FPGA    : in   STD_LOGIC;
		
		FPGA_VFO_B        : in   STD_LOGIC;
		FPGA_CSC          : out  STD_LOGIC
		
	 );
end BLDC_HDL_TopM;

architecture Behavioral of BLDC_HDL_TopM is
signal counter 					: std_logic_vector(7 DOWNTO 0):=(others=>'0');
signal Start_Send_Cmd 			: std_logic:='0';
signal Rs232_RecDataPkt_Done 	: std_logic:='0';
signal Rs422_RecDataPkt_Done 	: std_logic:='0';
signal Clk_100MHz_B  			: std_logic:='0';
signal Clk_20MHz  	   		: std_logic:='0';
signal dcm_locked     			: std_logic:='0';
signal sproc_rst     			: std_logic:='0';
signal Send_Cmd_Done 			: std_logic:='0';
signal CW_CCW_Rotation 			: std_logic:='0';
signal PWM_OUT       			: std_logic:='0';
signal SYNC_IN_rs232          : STD_LOGIC_VECTOR(0 DOWNTO 0);
signal SYNC_IN          		: STD_LOGIC_VECTOR(1 DOWNTO 0);
signal SYNC_OUT         		: STD_LOGIC_VECTOR(1 DOWNTO 0);
signal SYNC_OUT_rs232        	: STD_LOGIC_VECTOR(0 DOWNTO 0);
signal SpeedCtrl_VIO          : STD_LOGIC_VECTOR(3 DOWNTO 0);
signal CONTROL0         		: STD_LOGIC_VECTOR(35 DOWNTO 0);
signal srst_count       		: std_logic_vector(11 DOWNTO 0);
signal PRI      					: std_logic_vector(15 DOWNTO 0):=x"07D0";-- For Exam : PRI = 100uS => 100*1000/50 = 2000
signal DutyCycle					: std_logic_vector(15 DOWNTO 0):=x"03E8";-- For Exam : Duty = 50% => PRI*50/100 = 1000

component RS232_SendRecvPkt IS
  GENERIC(
    clk_freq  :  INTEGER    := 40_000_000;  --frequency of system clock in Hertz
    baud_rate :  INTEGER    := 115_200;      --data link baud rate in bits/second
    os_rate   :  INTEGER    := 16;          --oversampling rate to find center of receive bits (in samples per baud period)
    d_width   :  INTEGER    := 8;           --data bus width
    parity    :  INTEGER    := 0;           --0 for no parity, 1 for parity
    parity_eo :  STD_LOGIC  := '0');        --'0' for even, '1' for odd parity
  PORT(
		 clk      			:  IN   STD_LOGIC;  --system clock
		 rst    				:  IN   STD_LOGIC;  --ascynchronous reset
		 rx   				:  IN   STD_LOGIC;  --receive pin                          
		 tx       			:  OUT  STD_LOGIC;  --transmit pin
		 Start_Send_Cmd   :  IN   STD_LOGIC;  --Start Send Command
		 Send_Cmd_Done    :  OUT  STD_LOGIC;  
		 RecDataPkt_Done  :  OUT  STD_LOGIC 
	 );                           
END component;

component RS422_SendRecvPkt IS
  GENERIC(
    clk_freq  :  INTEGER    := 40_000_000;  --frequency of system clock in Hertz
    baud_rate :  INTEGER    := 115_200;      --data link baud rate in bits/second
    os_rate   :  INTEGER    := 16;          --oversampling rate to find center of receive bits (in samples per baud period)
    d_width   :  INTEGER    := 8;           --data bus width
    parity    :  INTEGER    := 0;           --0 for no parity, 1 for parity
    parity_eo :  STD_LOGIC  := '0');        --'0' for even, '1' for odd parity
  PORT(
		 clk      			:  IN   STD_LOGIC;  --system clock
		 rst    				:  IN   STD_LOGIC;  --ascynchronous reset
		 RE_422    		   :  OUT  STD_LOGIC; 
		 DE_422    		   :  OUT  STD_LOGIC; 
		 rx   				:  IN   STD_LOGIC;  --receive pin                          
		 tx       			:  OUT  STD_LOGIC;  --transmit pin
		 Start_Send_Cmd   :  IN   STD_LOGIC;  --Start Send Command
		 Send_Cmd_Done    :  OUT  STD_LOGIC; 
		 RecDataPkt_Done  :  OUT std_logic		 
	 );                           
END component;

component AD7606_DataSampling IS
  PORT(
		Clk_100MHz 			: in  STD_LOGIC;
		rst      			: in  STD_LOGIC;
      AD_OS             : out STD_LOGIC_VECTOR(2 Downto 0);
		AD_CONVST_A       : out STD_LOGIC;
		AD_CONVST_B       : out STD_LOGIC;
		AD_RESET          : out STD_LOGIC;
		AD_RD_SCLK        : out STD_LOGIC;
		AD_CS             : out STD_LOGIC;
		AD_BUSY           : in  STD_LOGIC;
		AD_FRSTDATA       : in  STD_LOGIC;
		ADC_DB            : in  STD_LOGIC_VECTOR(15 Downto 0)	
	 );                           
END component;


component BLDC_3Phase_SpeedCtrl IS
    PORT ( 
			Clk 			      : in  STD_LOGIC;  
			rst      			: in  STD_LOGIC;
			PRI               : in  STD_LOGIC_VECTOR(15 Downto 0); -- For Exam : PRI = 100uS => 100*1000/50 = 2000
			DutyCycle         : in  STD_LOGIC_VECTOR(15 Downto 0); -- For Exam : Duty = 50% => PRI*50/100 = 1000
			HallSens1         : in  STD_LOGIC;
			HallSens2         : in  STD_LOGIC;
			HallSens3         : in  STD_LOGIC;
			CW_CCW_Rotation   : in  STD_LOGIC; -- 1 => CW and 0 => CCW
		   PWM_UH_Phase      : out STD_LOGIC;
			PWM_UL_Phase      : out STD_LOGIC;
			PWM_VH_Phase      : out STD_LOGIC;
			PWM_VL_Phase      : out STD_LOGIC;
			PWM_WH_Phase      : out STD_LOGIC;
			PWM_WL_Phase      : out STD_LOGIC
		);
END component;

component RxTx_SendRecvPkt_VIO
  PORT (
		CONTROL 	: INOUT STD_LOGIC_VECTOR(35 DOWNTO 0);
		CLK 		: IN STD_LOGIC;
		SYNC_IN 	: IN STD_LOGIC_VECTOR(0 DOWNTO 0);
		SYNC_OUT : OUT STD_LOGIC_VECTOR(0 DOWNTO 0)
	 );

end component;

component RxTx_SendRecvPkt_ICON
  PORT (
		CONTROL0 : INOUT STD_LOGIC_VECTOR(35 DOWNTO 0)
	 );
end component;

component BLDC_3Phase_SpeedCtrl_VIO
  PORT (
			CONTROL 	: INOUT STD_LOGIC_VECTOR(35 DOWNTO 0);
			CLK 		: IN STD_LOGIC;
			SYNC_OUT : OUT STD_LOGIC_VECTOR(3 DOWNTO 0)
	 );

end component;

component BLDC_3Phase_SpeedCtrl_ICON
  PORT (
    CONTROL0 : INOUT STD_LOGIC_VECTOR(35 DOWNTO 0));

end component;
	
COMPONENT DCM_CLK_40MHz
	PORT(
			CLKIN_IN 			: IN std_logic;          
			CLKDV_OUT 			: OUT std_logic;
			CLKIN_IBUFG_OUT 	: OUT std_logic;
			CLK0_OUT 			: OUT std_logic;
			LOCKED_OUT 			: OUT std_logic
		);
	END COMPONENT;	
	
begin

--FPGA_VL_IN      <= '0'; --OUTPUT --> LOW
--FPGA_UL_IN      <= '0'; --OUTPUT --> LOW
--FPGA_WL_IN      <= '0'; --OUTPUT --> LOW
--FPGA_VH_IN      <= '0'; --OUTPUT --> LOW
--FPGA_UH_IN      <= '0'; --OUTPUT --> LOW
--FPGA_WH_IN      <= '0'; --OUTPUT --> LOW

-- EEPROM pins are held high; no I2C transactions are implemented.
-- CfgRst and FPGA_VFO_B are not consumed by the current RTL.
I2C_SDA_EEPROM      <= '1';
I2C_SCL_EEPROM      <= '1';

--UH_Monitoring      <= '1';
--VH_Monitoring      <= '1';

FPGA_CSC      <= '0';

Start_Send_Cmd <= counter(7);
--UH_Monitoring <= Rs232_RecDataPkt_Done;
UH_Monitoring <= '0';
VH_Monitoring <= Clk_20MHz;

process (Clk_100MHz_B)
begin
 if(rising_edge(Clk_100MHz_B)) then
	counter <= counter + '1';

 end if;
end process;

-- SERIAL / RS232: FPGA-level RX/TX connect to external level conversion.
-- VIO observes the active-low receive flag. Both wrappers ignore the VIO
-- Start_Send_Cmd input in their active TX trigger logic (see their comments).
Inst_RS232_SendRecvPkt : RS232_SendRecvPkt
     generic map (
        clk_freq        => clk_freq,
        baud_rate       => baud_rate,
        os_rate         => os_rate,
        d_width         => d_width,
        parity          => parity,
        parity_eo       => parity_eo
     )
  PORT MAP (
                clk         		=> Clk_100MHz_B,
                rst         		=> sproc_rst,
                rx          		=> FPGA_RX232,
                tx          		=> FPGA_TX232,
                Start_Send_Cmd   => SYNC_OUT_rs232(0),
                Send_Cmd_Done    => OPEN,
--                RecDataPkt_Done  => Rs232_RecDataPkt_Done
                RecDataPkt_Done  => SYNC_IN_rs232(0)
            );
				
-- SERIAL / RS422: a separate UART/parser with the same fixed reply bytes.
-- Its receive and send completion outputs are intentionally left open here.
Inst_RS422_SendRecvPkt : RS422_SendRecvPkt
     generic map (
        clk_freq        => clk_freq,
        baud_rate       => baud_rate,
        os_rate         => os_rate,
        d_width         => d_width,
        parity          => parity,
        parity_eo       => parity_eo
     )
  PORT MAP (
                clk         		=> Clk_100MHz_B,
                rst         		=> sproc_rst,
                RE_422           => RE_422,
                DE_422           => DE_422,
                rx          		=> RX_422,
                tx          		=> TX_422,
                Start_Send_Cmd   => SYNC_OUT_rs232(0),
                Send_Cmd_Done    => open,
                RecDataPkt_Done  => open
            );				

-- PRI=2000 and DutyCycle=1000 at 20 MHz give nominal 10 kHz / 50% PWM.
-- Direction remains at its initialized zero value (CW in the controller).
Inst_BLDC_3Phase_SpeedCtrl : BLDC_3Phase_SpeedCtrl
  PORT MAP (
                Clk       			=> Clk_20MHz,
                rst       			=> sproc_rst,
                PRI       			=> PRI,       -- For Exam : PRI = 100uS => 100*1000/50 = 2000
                DutyCycle 			=> DutyCycle, -- For Exam : Duty = 50% => PRI*50/100 = 1000
                HallSens1 			=> HallSens1_FPGA,
                HallSens2 			=> HallSens2_FPGA,
                HallSens3 			=> HallSens3_FPGA,
                CW_CCW_Rotation 	=> CW_CCW_Rotation,
--					 HallSens1 			=> SpeedCtrl_VIO(0),
--                HallSens2 			=> SpeedCtrl_VIO(1),
--                HallSens3 			=> SpeedCtrl_VIO(2),
--                CW_CCW_Rotation 	=> SpeedCtrl_VIO(3),
                PWM_UH_Phase     => FPGA_UH_IN,
                PWM_UL_Phase     => FPGA_UL_IN,
                PWM_VH_Phase     => FPGA_VH_IN,
                PWM_VL_Phase     => FPGA_VL_IN,
                PWM_WH_Phase     => FPGA_WH_IN,
                PWM_WL_Phase     => FPGA_WL_IN
            );
				
-- Despite the ADC port's name, this connection supplies 20 MHz. Captured
-- ADC words remain internal to that module; no serial telemetry path exists.
Inst_AD7606_DataSampling : AD7606_DataSampling

  PORT MAP (
                Clk_100MHz       => Clk_20MHz,
                rst         		=> sproc_rst,
                AD_OS          	=> AD_OS,
                AD_CONVST_A      => AD_CONVST_A,
                AD_CONVST_B      => AD_CONVST_B,
                AD_RESET         => AD_RESET,
                AD_RD_SCLK       => AD_RD_SCLK,
                AD_CS            => AD_CS,
                AD_BUSY          => AD_BUSY,
                AD_FRSTDATA      => AD_FRSTDATA,
                ADC_DB           => ADC_DB
            );

--Inst_BLDC_SpeedCtrl_VIO : BLDC_3Phase_SpeedCtrl_VIO
--  port map (
--				CONTROL 	=> CONTROL0,
--				CLK 		=> Clk_20MHz,
--				SYNC_OUT => SpeedCtrl_VIO
--				);
--
--Inst_BLDC_SpeedCtrl_ICON : BLDC_3Phase_SpeedCtrl_ICON
--  port map (
--				CONTROL0 => CONTROL0
--				);
	 
Inst_RxTx_SendRecvPkt_VIO : RxTx_SendRecvPkt_VIO
  port map (
		CONTROL 	=> CONTROL0,
		CLK 		=> Clk_100MHz_B,
		SYNC_IN 	=> SYNC_IN_rs232,
		SYNC_OUT => SYNC_OUT_rs232
	 );
	 
Inst_RxTx_SendRecvPkt_ICON : RxTx_SendRecvPkt_ICON
  port map (
    CONTROL0 => CONTROL0
	 );	
	

Inst_DCM_CLK_40MHz: DCM_CLK_40MHz 
PORT MAP(
		CLKIN_IN 			=> Clk_100MHz, --40MHz
		CLKDV_OUT         => Clk_20MHz, -- 20MHz
		CLKIN_IBUFG_OUT 	=> open,
		CLK0_OUT 			=> Clk_100MHz_B, -- 40MHz
		LOCKED_OUT 			=> dcm_locked 
	);	
	
-- Reset asserts when DCM lock is lost and releases after the counter reaches
-- 0x190 (400 clocks, about 10 us at 40 MHz, plus the release edge).
-- The older inline "2 us" note below does not match this clock/count pair.
power_on_reset_prc : process(Clk_100MHz_B,dcm_locked)
begin
    if (dcm_locked ='0') then
		srst_count <= x"000";    
		sproc_rst  <= '1';                           
    else
        if (rising_edge(Clk_100MHz_B)) then
			  if srst_count = x"190" then -- Reset all of system after 2 us past from power ON.
					sproc_rst <= '0';
			  else
					srst_count <= srst_count + '1';
			  end if;
         end if;                    
    end if;
end process;	
end Behavioral;

