-------------------------------------------------------------------------------
-- Copyright (c) 2023 Xilinx, Inc.
-- All Rights Reserved
-------------------------------------------------------------------------------
--   ____  ____
--  /   /\/   /
-- /___/  \  /    Vendor     : Xilinx
-- \   \   \/     Version    : 14.7
--  \   \         Application: XILINX CORE Generator
--  /   /         Filename   : BLDC_3Phase_SpeedCtrl_VIO.vhd
-- /___/   /\     Timestamp  : Mon Jan 30 19:57:35 Pacific Standard Time 2023
-- \   \  /  \
--  \___\/\___\
--
-- Design Name: VHDL Synthesis Wrapper
-------------------------------------------------------------------------------
-- This wrapper is used to integrate with Project Navigator and PlanAhead

LIBRARY ieee;
USE ieee.std_logic_1164.ALL;
ENTITY BLDC_3Phase_SpeedCtrl_VIO IS
  port (
    CONTROL: inout std_logic_vector(35 downto 0);
    CLK: in std_logic;
    SYNC_OUT: out std_logic_vector(3 downto 0));
END BLDC_3Phase_SpeedCtrl_VIO;

ARCHITECTURE BLDC_3Phase_SpeedCtrl_VIO_a OF BLDC_3Phase_SpeedCtrl_VIO IS
BEGIN

END BLDC_3Phase_SpeedCtrl_VIO_a;
