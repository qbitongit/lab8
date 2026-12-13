-------------------------------------------------------------------------------
-- Dr. Kaputa
-- dj roomba 3000 test bench
-------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity dj_roomba_3000_tb is
end dj_roomba_3000_tb;

architecture arch of dj_roomba_3000_tb is

  component dj_roomba_3000 is
    port(
      clk                 : in std_logic;
      reset               : in std_logic;
      execute_btn         : in std_logic;
      sync                : in std_logic;
      led                 : out std_logic_vector(7 downto 0);
      audio_out           : out std_logic_vector(15 downto 0)
    );
  end component;

  component generic_counter is
    generic (
      max_count        : integer range 0 to 10000 := 3
    );
    port (
      clk              : in  std_logic;
      reset            : in  std_logic;
      output           : out std_logic
    );
  end component;

  constant period     : time := 20 ns;
  signal clk          : std_logic := '0';
  signal reset        : std_logic := '1';
  signal execute_btn  : std_logic := '1';
  signal sync         : std_logic := '0';
  signal led          : std_logic_vector(7 downto 0);
  signal audio_out    : std_logic_vector(15 downto 0);

begin

  uut: generic_counter
    generic map (
      max_count => 10
    )
    port map(
      clk       => clk,
      reset     => reset,
      output    => sync
    );

  dj_roomba : dj_roomba_3000
    port map(
      clk         => clk,
      reset       => reset,
      execute_btn => execute_btn,
      sync        => sync,
      led         => led,
      audio_out   => audio_out
    );

  -- 50 MHz clock process
  clock: process
  begin
    clk <= not clk;
    wait for period / 2;
  end process;

  -- Reset and button stimulus process stepping through instructions 0..9
  stimulus: process
    procedure press_execute is
    begin
      execute_btn <= '0';
      wait for 2 * period;
      execute_btn <= '1';
    end procedure;
  begin
    -- Hold reset for 2 clock cycles (PC=0, Play once)
    reset       <= '1';
    execute_btn <= '1';
    wait for 2 * period;
    reset <= '0';

    -- PC=0: Play once (00000000) -> wait for sync to advance address 0 -> 1
    wait for 300 ns;
    assert led = x"00"
      report "PC=0: expected led=0x00 (Play once)" severity error;
    assert audio_out = std_logic_vector(to_signed(1288, 16))
      report "PC=0: expected audio_out=1288 after first sync" severity error;

    -- PC=1: Play repeating (00100000)
    press_execute;
    wait for 460 ns;
    assert led = x"20"
      report "PC=1: expected led=0x20 (Play repeat)" severity error;

    -- PC=2: Stop (11000000) -> pointer resets to 0
    press_execute;
    wait for 360 ns;
    assert led = x"C0"
      report "PC=2: expected led=0xC0 (Stop)" severity error;
    assert audio_out = std_logic_vector(to_signed(0, 16))
      report "PC=2: expected audio_out=0 while stopped" severity error;

    -- PC=3: Play repeating (00100000) -> starts from 0
    press_execute;
    wait for 460 ns;
    assert led = x"20"
      report "PC=3: expected led=0x20 (Play repeat)" severity error;

    -- PC=4: Pause (01000000) -> holds current audio sample across sync pulses
    press_execute;
    wait for 160 ns;
    assert led = x"40"
      report "PC=4: expected led=0x40 (Pause)" severity error;
    wait for 300 ns;

    -- PC=5: Play once (00000000) -> resumes from paused address
    press_execute;
    wait for 460 ns;
    assert led = x"00"
      report "PC=5: expected led=0x00 (Play once resume)" severity error;

    -- PC=6: Seek half way (10010000 -> addr 8192, data[8192] = -5741)
    press_execute;
    wait for 360 ns;
    assert led = x"90"
      report "PC=6: expected led=0x90 (Seek halfway)" severity error;
    assert audio_out = std_logic_vector(to_signed(-5741, 16))
      report "PC=6: expected audio_out=-5741 at seek address 8192" severity error;

    -- PC=7: Play once (00000000) -> plays forward from 8192 (data[8193]=-6041)
    press_execute;
    wait for 460 ns;
    assert led = x"00"
      report "PC=7: expected led=0x00 (Play once from 8192)" severity error;

    -- PC=8: Stop (11000000) -> pointer resets to 0
    press_execute;
    wait for 360 ns;
    assert led = x"C0"
      report "PC=8: expected led=0xC0 (Stop)" severity error;
    assert audio_out = std_logic_vector(to_signed(0, 16))
      report "PC=8: expected audio_out=0 while stopped" severity error;

    -- PC=9: Play once (00000000) -> plays from 0
    press_execute;
    wait for 460 ns;
    assert led = x"00"
      report "PC=9: expected led=0x00 (Play once from 0)" severity error;

    report "All DJ Roomba 3000 simulation checks passed!" severity note;
    wait;
  end process;

end arch;
