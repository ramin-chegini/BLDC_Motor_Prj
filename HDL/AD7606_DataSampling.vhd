----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date:    10:39:43 01/05/2023 
-- Design Name: 
-- Module Name:    AD7606_DataSampling - Behavioral 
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

-- Four-channel, 16-bit parallel ADC read sequencer. The top-level supplies
-- 20 MHz to Clk_100MHz despite its historical name (50 ns per clock).
-- Conversion strobes are followed by BUSY completion, first-word capture on
-- FRSTDATA, and three further parallel reads. Data stays in AD_Databuff;
-- the optional debug VIO is commented out and no serial output is connected.
entity AD7606_DataSampling is
    Port 
	 ( 
		Clk_100MHz 			: in  STD_LOGIC;  -- 40MHz 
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
end AD7606_DataSampling;

architecture Behavioral of AD7606_DataSampling is

signal sAD_RESET   				: STD_LOGIC:='0';
signal sAD_RESET_B 				: STD_LOGIC:='0';
signal sAD_CS 		 				: STD_LOGIC:='1';
signal sAD_CS_B    				: STD_LOGIC:='1';
signal sAD_RD_SCLK    			: STD_LOGIC:='1';
signal sAD_RD_SCLK_B    		: STD_LOGIC:='1';
signal sAD_CONVST_A     		: STD_LOGIC:='1';
signal sAD_CONVSTA_B    		: STD_LOGIC:='1';
signal sAD_CONVST_B     		: STD_LOGIC:='1';
signal sAD_CONVSTB_B    		: STD_LOGIC:='1';
signal sAD_BUSY         		: STD_LOGIC:='0';
signal sAD_BUSY_Prev    		: STD_LOGIC:='0';
signal sAD_FRSTDATA    			: STD_LOGIC:='0';
signal sAD_FRSTDATA_Prev   	: STD_LOGIC:='0';
signal sADC_DB             	: STD_LOGIC_VECTOR(15 Downto 0);	
signal DlyFor_Next_Conversion : STD_LOGIC_VECTOR(23 Downto 0);	
signal CONTROL0 					: STD_LOGIC_VECTOR(35 Downto 0);	
signal SYNC_IN 					: STD_LOGIC_VECTOR(63 Downto 0);	

type Memory_4_16 is array (0 to 3) of std_logic_vector(15 downto 0);
signal AD_Databuff		: Memory_4_16  := (others=>((others=>'0')));
signal AD_ChIdx         : integer range 0 to 3;


 TYPE Module_StateType is(
                                        AD_Idel_ST,                   
                                        AD_RESET_ST,                   
                                        AD_RESET_2CLK_ST,                   
                                        AD_RESET_LOW_ST,                   
                                        AD_CONVST_A_ST,
                                        AD_CONVST_B_ST,
                                        AD_CONVST_B_HIGH_ST,
                                        WaitFor_FallingE_BUSY_ST,
                                        AD_CS_FallingE_ST,
                                        AD_RD_SCLK_FallingE_ST,
                                        AD_RD_SCLK_RisingE_234_ST,
                                        AD_RD_SCLK_FallingE_234_ST,
                                        AD_Rd_DataBus_V2_3_4_ST,
                                        AD_Rd_DataBus_Finished_ST
                                        
                                    );
signal  Module_State,Module_Next_State  : Module_StateType:= AD_Idel_ST; 

component AD7606_Data_VIO
  PORT (
			CONTROL 	: INOUT STD_LOGIC_VECTOR(35 DOWNTO 0);
			CLK 		: IN STD_LOGIC;
			SYNC_IN 	: IN STD_LOGIC_VECTOR(63 DOWNTO 0));

end component;

component AD7606_Data_ICON
  PORT (
		CONTROL0 : INOUT STD_LOGIC_VECTOR(35 DOWNTO 0)
	 );

end component;

begin


-- Oversampling selection is fixed. BUSY/FRSTDATA and the data bus are used
-- directly; this module provides no explicit input synchronizer or timeout.
AD_OS        <= "000";
AD_CONVST_A  <= sAD_CONVST_A;
AD_CONVST_B  <= sAD_CONVST_B;
AD_RESET     <= sAD_RESET;
AD_RD_SCLK   <= sAD_RD_SCLK;
AD_CS        <= sAD_CS;
sAD_BUSY     <= AD_BUSY;
sAD_FRSTDATA <= AD_FRSTDATA;
sADC_DB      <= ADC_DB;

MGMT_SendPkt_SYNC_PROC : process (Clk_100MHz,rst,sAD_BUSY,sAD_FRSTDATA) 
begin
	if (rst = '1') then
		Module_State				<= AD_Idel_ST;
		sAD_CS						<= '1';		
		sAD_RD_SCLK	   			<= '1';		
		sAD_CONVST_A				<= '1';		
		sAD_RESET   				<= '0';		
		sAD_CONVST_B				<= '1';		
		sAD_BUSY_Prev				<= '0';		
		sAD_FRSTDATA_Prev			<= '0';
		AD_ChIdx	         		<=  0;	
		DlyFor_Next_Conversion	<=(others => '0');
		AD_Databuff             <=(others=>((others=>'0')));        
	else 
		if rising_edge(Clk_100MHz) then  
			Module_State  		<= Module_Next_State; 
			sAD_RESET 			<= sAD_RESET_B;
			sAD_CS 				<= sAD_CS_B;
			sAD_RD_SCLK 		<= sAD_RD_SCLK_B;
			sAD_CONVST_A 		<= sAD_CONVSTA_B;
			sAD_CONVST_B 		<= sAD_CONVSTB_B;
			sAD_BUSY_Prev 		<= sAD_BUSY;
			sAD_FRSTDATA_Prev <= sAD_FRSTDATA;
			
			if(Module_State = AD_RESET_ST) then
				AD_ChIdx 					<= 0;
				DlyFor_Next_Conversion	<= (others => '0');
				AD_Databuff             <=(others=>((others=>'0')));  
			elsif(Module_State = AD_RESET_LOW_ST) then
				AD_ChIdx 					<= 0;
				DlyFor_Next_Conversion	<= (others => '0');
				AD_Databuff             <=(others=>((others=>'0')));  
			elsif(Module_State = AD_RD_SCLK_FallingE_ST) then
				if(sAD_FRSTDATA_Prev = '0' and sAD_FRSTDATA = '1') then
					AD_Databuff(AD_ChIdx) <= sADC_DB;
				end if;
			elsif(Module_State = AD_RD_SCLK_FallingE_234_ST) then
				AD_ChIdx <= AD_ChIdx + 1;
			elsif(Module_State = AD_Rd_DataBus_V2_3_4_ST) then
				AD_Databuff(AD_ChIdx) <= sADC_DB;
			elsif(Module_State = AD_Rd_DataBus_Finished_ST) then
				DlyFor_Next_Conversion <= DlyFor_Next_Conversion + '1';
			end if;  
		end if;
	end if; 
end process;  

MGMT_SendPkt_SYNC_DECODE : process (Module_State)
begin
		case (Module_State) is 	 
			when AD_Idel_ST =>
				sAD_RESET_B 		<= '0';
				sAD_CS_B    		<= '1';
				sAD_RD_SCLK_B  	<= '1';
				sAD_CONVSTA_B  	<= '1';
				sAD_CONVSTB_B  	<= '1';
			when AD_RESET_ST =>
				sAD_RESET_B 		<= '1';
				sAD_CS_B    		<= '1';
				sAD_RD_SCLK_B  	<= '1';
				sAD_CONVSTA_B  	<= '1';
				sAD_CONVSTB_B  	<= '1';
			when AD_RESET_2CLK_ST =>
				sAD_RESET_B 		<= '1';
				sAD_CS_B    		<= '1';
				sAD_RD_SCLK_B  	<= '1';
				sAD_CONVSTA_B  	<= '1';
				sAD_CONVSTB_B  	<= '1';	
			when AD_RESET_LOW_ST =>
				sAD_RESET_B 		<= '0';
				sAD_CS_B    		<= '1';
				sAD_RD_SCLK_B  	<= '1';
				sAD_CONVSTA_B  	<= '1';
				sAD_CONVSTB_B  	<= '1';					
			when AD_CONVST_A_ST =>
				sAD_RESET_B 		<= '0';
				sAD_CS_B    		<= '1';
				sAD_RD_SCLK_B  	<= '1';
				sAD_CONVSTA_B  	<= '0';
				sAD_CONVSTB_B  	<= '1';			
			when AD_CONVST_B_ST =>
				sAD_RESET_B 		<= '0';
				sAD_CS_B    		<= '1';
				sAD_RD_SCLK_B  	<= '1';
				sAD_CONVSTA_B  	<= '1';
				sAD_CONVSTB_B  	<= '0';
			when AD_CONVST_B_HIGH_ST =>
				sAD_RESET_B 		<= '0';
				sAD_CS_B    		<= '1';
				sAD_RD_SCLK_B  	<= '1';
				sAD_CONVSTA_B  	<= '1';
				sAD_CONVSTB_B  	<= '1';
			when WaitFor_FallingE_BUSY_ST =>
				sAD_RESET_B 		<= '0';
				sAD_CS_B    		<= '1';
				sAD_RD_SCLK_B  	<= '1';
				sAD_CONVSTA_B  	<= '1';
				sAD_CONVSTB_B  	<= '1';
			when AD_CS_FallingE_ST =>
				sAD_RESET_B 		<= '0';
				sAD_CS_B    		<= '0';
				sAD_RD_SCLK_B  	<= '1';
				sAD_CONVSTA_B  	<= '1';
				sAD_CONVSTB_B  	<= '1';
			when AD_RD_SCLK_FallingE_ST =>
				sAD_RESET_B 		<= '0';
				sAD_CS_B    		<= '0';
				sAD_RD_SCLK_B  	<= '0';
				sAD_CONVSTA_B  	<= '1';
				sAD_CONVSTB_B  	<= '1';
			when AD_RD_SCLK_RisingE_234_ST =>
				sAD_RESET_B 		<= '0';
				sAD_CS_B    		<= '0';
				sAD_RD_SCLK_B  	<= '1';
				sAD_CONVSTA_B  	<= '1';
				sAD_CONVSTB_B  	<= '1';
			when AD_RD_SCLK_FallingE_234_ST =>
				sAD_RESET_B 		<= '0';
				sAD_CS_B    		<= '0';
				sAD_RD_SCLK_B  	<= '0';
				sAD_CONVSTA_B  	<= '1';
				sAD_CONVSTB_B  	<= '1';
			when AD_Rd_DataBus_V2_3_4_ST =>
				sAD_RESET_B 		<= '0';
				sAD_CS_B    		<= '0';
				sAD_RD_SCLK_B  	<= '0';
				sAD_CONVSTA_B  	<= '1';
				sAD_CONVSTB_B  	<= '1';
			when AD_Rd_DataBus_Finished_ST =>
				sAD_RESET_B 		<= '0';
				sAD_CS_B    		<= '1';
				sAD_RD_SCLK_B  	<= '1';
				sAD_CONVSTA_B  	<= '1';
				sAD_CONVSTB_B  	<= '1';					
		end case; 
end process;

MGMT_SendPkt_SYNC_NEXT_STATE_DECODE : process (Module_State,sAD_BUSY,sAD_BUSY_Prev,sAD_FRSTDATA_Prev,sAD_FRSTDATA,AD_ChIdx,DlyFor_Next_Conversion)
begin
 
	Module_Next_State <= Module_State; 

	case (Module_State) is 
		when AD_Idel_ST =>
			Module_Next_State <= AD_RESET_ST; 		
		when AD_RESET_ST => 
			Module_Next_State <= AD_RESET_2CLK_ST;
		when AD_RESET_2CLK_ST => 
			Module_Next_State <= AD_RESET_LOW_ST; 			
		when AD_RESET_LOW_ST =>
			Module_Next_State <= AD_CONVST_A_ST; 
		when AD_CONVST_A_ST =>
			Module_Next_State <= AD_CONVST_B_ST;
		when AD_CONVST_B_ST =>
			Module_Next_State <= AD_CONVST_B_HIGH_ST;
		when AD_CONVST_B_HIGH_ST =>
--			if(sAD_BUSY_Prev = '0' and sAD_BUSY = '1') then
			if(sAD_BUSY = '1') then
				Module_Next_State <= WaitFor_FallingE_BUSY_ST;
			end if;
		when WaitFor_FallingE_BUSY_ST =>
			if(sAD_BUSY = '0') then
--			if(sAD_BUSY_Prev = '1' and sAD_BUSY = '0') then
				Module_Next_State <= AD_CS_FallingE_ST;
			end if;
		when AD_CS_FallingE_ST =>
			Module_Next_State <= AD_RD_SCLK_FallingE_ST;
		-- Capture logic requires a FRSTDATA rising edge while this state
		-- is active, although the next-state test below only checks its level.
		when AD_RD_SCLK_FallingE_ST =>
--			if(sAD_FRSTDATA_Prev = '0' and sAD_FRSTDATA = '1') then
			if(sAD_FRSTDATA = '1') then
				Module_Next_State <= AD_RD_SCLK_RisingE_234_ST;
			end if;
		when AD_RD_SCLK_RisingE_234_ST =>
			Module_Next_State <= AD_RD_SCLK_FallingE_234_ST;
		when AD_RD_SCLK_FallingE_234_ST =>
			Module_Next_State <= AD_Rd_DataBus_V2_3_4_ST;
		when AD_Rd_DataBus_V2_3_4_ST =>
			if(AD_ChIdx < 3) then
				Module_Next_State <= AD_RD_SCLK_RisingE_234_ST;
			else
				Module_Next_State <= AD_Rd_DataBus_Finished_ST;
			end if;
		-- 0x0F4240 is 1,000,000 clocks: approximately 50 ms at 20 MHz,
		-- plus sequencing overhead. AD_RESET_LOW_ST clears the next cycle.
		when AD_Rd_DataBus_Finished_ST =>
			if(DlyFor_Next_Conversion = x"0F4240") then -- After 50mSEC
				Module_Next_State <= AD_RESET_LOW_ST;
			end if;
	end case; 
end process; 

SYNC_IN <= AD_Databuff(3)&AD_Databuff(2)&AD_Databuff(1)&AD_Databuff(0);

--Inst_AD7606_Data_VIO : AD7606_Data_VIO
--  port map (
--				CONTROL 	=> CONTROL0,
--				CLK 		=> Clk_100MHz,
--				SYNC_IN 	=> SYNC_IN
--				);
--
--Inst_AD7606_Data_ICON : AD7606_Data_ICON
--  port map (
--				CONTROL0 => CONTROL0
--				);
	 
end Behavioral;

