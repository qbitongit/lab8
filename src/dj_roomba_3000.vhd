-- Dr. Kaputa
-- Lab 8: DJ Roomba 3000 

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity dj_roomba_3000 is 
  port(
    clk                 : in std_logic;
    reset               : in std_logic;
    execute_btn         : in std_logic;
    sync                : in std_logic;
    led                 : out std_logic_vector(7 downto 0);
    audio_out           : out std_logic_vector(15 downto 0)
  );
end dj_roomba_3000;

architecture beh of dj_roomba_3000 is
  -- instruction memory
  component rom_instructions
    port(
      address    : in std_logic_vector(4 downto 0);
      clock      : in std_logic := '1';
      q          : out std_logic_vector(7 downto 0)
    );
  end component;
  
  -- data memory
  component rom_data
    port(
      address    : in std_logic_vector(13 downto 0);
      clock      : in std_logic := '1';
      q          : out std_logic_vector(15 downto 0)
    );
  end component;

  -- button edge synchronizer (detects active-low button press on KEY(1))
  component rising_edge_synchronizer
    port(
      clk        : in std_logic;
      reset      : in std_logic;
      input      : in std_logic;
      edge       : out std_logic
    );
  end component;

  type state_type is (idle, fetch, decode, execute, decode_error);

  signal state_reg                : state_type := idle;
  signal state_next               : state_type := idle;

  signal edge                     : std_logic := '0';
  signal pc                       : unsigned(4 downto 0) := (others => '0');
  signal fetch_cnt                : unsigned(1 downto 0) := (others => '0');

  signal instruction              : std_logic_vector(7 downto 0) := (others => '0');
  signal instruction_reg          : std_logic_vector(7 downto 0) := (others => '0');
  signal opcode                   : std_logic_vector(1 downto 0);
  signal repeat                   : std_logic;
  signal seek_address             : std_logic_vector(4 downto 0);

  signal is_playing               : std_logic := '1';
  signal data_address             : std_logic_vector(13 downto 0) := (others => '0');
  signal data_address_reg         : unsigned(13 downto 0) := (others => '0');
  signal data_address_play        : unsigned(13 downto 0);
  signal data_address_play_repeat : unsigned(13 downto 0);
  signal data_address_stop        : unsigned(13 downto 0);
  signal data_address_seek        : unsigned(13 downto 0);
  signal data_address_pause       : unsigned(13 downto 0);

  constant MAX_DATA_ADDR          : unsigned(13 downto 0) := to_unsigned(16383, 14);

begin

  -- Synchronize execute button press
  u_edge_sync : rising_edge_synchronizer
    port map (
      clk   => clk,
      reset => reset,
      input => execute_btn,
      edge  => edge
    );

  -- Instruction ROM (2-cycle read latency: registered address + registered output)
  u_rom_instructions_inst : rom_instructions
    port map (
      address => std_logic_vector(pc),
      clock   => clk,
      q       => instruction
    );

  -- Audio data ROM
  u_rom_data_inst : rom_data
    port map (
      address => data_address,
      clock   => clk,
      q       => audio_out
    );

  -- Instruction field decoding
  opcode       <= instruction(7 downto 6);
  seek_address <= instruction(4 downto 0);

  -- Candidate next data addresses
  data_address_play_repeat <= data_address_reg + 1;
  data_address_play        <= (others => '0') when data_address_reg = MAX_DATA_ADDR else
                              data_address_reg + 1;
  data_address_stop        <= (others => '0');
  data_address_pause       <= data_address_reg;
  data_address_seek        <= unsigned(seek_address & "000000000");

  data_address <= std_logic_vector(data_address_reg);
  led          <= instruction_reg;

  -- Combinational next-state logic
  fsm_next : process(state_reg, edge, fetch_cnt, opcode, seek_address)
  begin
    state_next <= state_reg;
    case state_reg is
      when idle =>
        if edge = '1' then
          state_next <= fetch;
        end if;

      when fetch =>
        -- Wait for 2-cycle synchronous ROM read latency after PC increments
        if fetch_cnt = "01" then
          state_next <= decode;
        end if;

      when decode =>
        -- Disallow seeking to address 0 (SK[4:0] = "00000")
        if (opcode = "10") and (seek_address = "00000") then
          state_next <= decode_error;
        else
          state_next <= execute;
        end if;

      when execute =>
        state_next <= idle;

      when decode_error =>
        state_next <= idle;

      when others =>
        state_next <= idle;
    end case;
  end process;

  -- Sequential state, instruction execution, and audio address pointer update
  fsm_seq : process(clk, reset)
  begin
    if reset = '1' then
      state_reg        <= idle;
      pc               <= (others => '0');
      fetch_cnt        <= (others => '0');
      instruction_reg  <= (others => '0');
      is_playing       <= '1';
      repeat           <= '0';
      data_address_reg <= (others => '0');
    elsif rising_edge(clk) then
      state_reg <= state_next;

      -- Advance audio pointer on sync tick while playing
      if (sync = '1') and (is_playing = '1') then
        if repeat = '1' then
          data_address_reg <= data_address_play_repeat;
        elsif data_address_reg = MAX_DATA_ADDR then
          data_address_reg <= (others => '0');
          is_playing       <= '0';
        else
          data_address_reg <= data_address_play;
        end if;
      end if;

      case state_reg is
        when idle =>
          fetch_cnt <= (others => '0');
          if edge = '1' then
            pc <= pc + 1;
          end if;

        when fetch =>
          fetch_cnt <= fetch_cnt + 1;

        when decode =>
          fetch_cnt <= (others => '0');

        when execute =>
          instruction_reg <= instruction;
          case opcode is
            when "00" => -- Play (RPT = instruction(5))
              is_playing <= '1';
              repeat     <= instruction(5);

            when "01" => -- Pause
              is_playing       <= '0';
              data_address_reg <= data_address_pause;

            when "10" => -- Seek
              is_playing       <= '0';
              data_address_reg <= data_address_seek;

            when "11" => -- Stop
              is_playing       <= '0';
              data_address_reg <= data_address_stop;

            when others =>
              null;
          end case;

        when decode_error =>
          -- Ignore invalid instruction and keep current playback state
          null;

        when others =>
          state_reg <= idle;
      end case;
    end if;
  end process;

end beh;
