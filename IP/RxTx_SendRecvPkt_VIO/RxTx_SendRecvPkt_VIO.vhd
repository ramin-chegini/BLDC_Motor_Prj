-------------------------------------------------------------------------------
-- Copyright (c) 2023 Xilinx, Inc.
-- All Rights Reserved
-------------------------------------------------------------------------------
--   ____  ____
--  /   /\/   /
-- /___/  \  /    Vendor     : Xilinx
-- \   \   \/     Version    : 14.7
--  \   \         Application: XILINX CORE Generator
--  /   /         Filename   : RxTx_SendRecvPkt_VIO.vhd
-- /___/   /\     Timestamp  : Fri Feb 03 16:07:36 Iran Standard Time 2023
-- \   \  /  \
--  \___\/\___\
--
-- Design Name: VHDL Synthesis Wrapper
-------------------------------------------------------------------------------
-- This wrapper is used to integrate with Project Navigator and PlanAhead

LIBRARY ieee;
USE ieee.std_logic_1164.ALL;
ENTITY RxTx_SendRecvPkt_VIO IS
  port (
    CONTROL: inout std_logic_vector(35 downto 0);
    CLK: in std_logic;
    SYNC_IN: in std_logic_vector(0 to 0);
    SYNC_OUT: out std_logic_vector(0 to 0));
END RxTx_SendRecvPkt_VIO;

ARCHITECTURE RxTx_SendRecvPkt_VIO_a OF RxTx_SendRecvPkt_VIO IS
BEGIN

END RxTx_SendRecvPkt_VIO_a;
