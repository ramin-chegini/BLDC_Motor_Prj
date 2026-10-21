-------------------------------------------------------------------------------
-- Copyright (c) 2023 Xilinx, Inc.
-- All Rights Reserved
-------------------------------------------------------------------------------
--   ____  ____
--  /   /\/   /
-- /___/  \  /    Vendor     : Xilinx
-- \   \   \/     Version    : 14.7
--  \   \         Application: XILINX CORE Generator
--  /   /         Filename   : AD7606_Data_VIO.vhd
-- /___/   /\     Timestamp  : Wed Jan 18 13:31:26 Iran Standard Time 2023
-- \   \  /  \
--  \___\/\___\
--
-- Design Name: VHDL Synthesis Wrapper
-------------------------------------------------------------------------------
-- This wrapper is used to integrate with Project Navigator and PlanAhead

LIBRARY ieee;
USE ieee.std_logic_1164.ALL;
ENTITY AD7606_Data_VIO IS
  port (
    CONTROL: inout std_logic_vector(35 downto 0);
    CLK: in std_logic;
    SYNC_IN: in std_logic_vector(63 downto 0));
END AD7606_Data_VIO;

ARCHITECTURE AD7606_Data_VIO_a OF AD7606_Data_VIO IS
BEGIN

END AD7606_Data_VIO_a;
