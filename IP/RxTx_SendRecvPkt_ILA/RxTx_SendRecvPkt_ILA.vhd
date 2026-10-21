-------------------------------------------------------------------------------
-- Copyright (c) 2023 Xilinx, Inc.
-- All Rights Reserved
-------------------------------------------------------------------------------
--   ____  ____
--  /   /\/   /
-- /___/  \  /    Vendor     : Xilinx
-- \   \   \/     Version    : 14.7
--  \   \         Application: XILINX CORE Generator
--  /   /         Filename   : RxTx_SendRecvPkt_ILA.vhd
-- /___/   /\     Timestamp  : Fri Feb 03 16:39:24 Iran Standard Time 2023
-- \   \  /  \
--  \___\/\___\
--
-- Design Name: VHDL Synthesis Wrapper
-------------------------------------------------------------------------------
-- This wrapper is used to integrate with Project Navigator and PlanAhead

LIBRARY ieee;
USE ieee.std_logic_1164.ALL;
ENTITY RxTx_SendRecvPkt_ILA IS
  port (
    CONTROL: inout std_logic_vector(35 downto 0);
    CLK: in std_logic;
    TRIG0: in std_logic_vector(7 downto 0);
    TRIG1: in std_logic_vector(1 downto 0));
END RxTx_SendRecvPkt_ILA;

ARCHITECTURE RxTx_SendRecvPkt_ILA_a OF RxTx_SendRecvPkt_ILA IS
BEGIN

END RxTx_SendRecvPkt_ILA_a;
