library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_ARITH.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;

-- Stability filter for both rising and falling Hall transitions. Any input
-- change restarts the counter; after roughly 100 stable clocks (~5 us at
-- 20 MHz), dout follows din. This is not a two-flop input synchronizer.
-- dout has no reset assignment and stays unknown/held until a stable update.
entity DebounceRiseTime is
    port 
        ( 
        Clk  : in std_logic;
        rst  : in std_logic;
        din  : in std_logic;
        dout : out std_logic
        );
end DebounceRiseTime;

architecture bh of DebounceRiseTime is

constant WaitCnt: integer := 100;-- = wait(s) * clk freq.(Hz) = 5us by 20Mhz   		
signal cntr : std_logic_vector(25 downto 0);
signal DinD1 : std_logic;

begin

 process(Clk,rst,din)
 begin
	  if(rst = '1') then
		cntr  <= (others => '0');
		DinD1 <= '0';
	  else
		  if rising_edge(Clk) then
				DinD1 <= din;
				if DinD1 /= din then
					 cntr <= (others => '0');
				else
					 if cntr >= WaitCnt then 
						dout <= din;
					 else
						cntr <= cntr + 1;
					 end if;
				end if;
		  end if; 
	  end if; 
 end process;

end bh;

