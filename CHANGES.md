# What this fork changes

Based on [ika-musume/ikacore_CV1k](https://github.com/ika-musume/ikacore_CV1k), commit 7f80d03 (19 December 2026). State of 25 December 2026.

- **More games:** game files for more CV1000 sets, beside the four of the original.
- **Timing closer to a real board:** the speed of the CPU, the sound chip, the graphics flash and the settings chip.
- **Bug fixes:** three in the CPU, one in the sound chip, one in the blitter.

**It isn't exact yet.** On a MiSTer the timing is closer to a real board than before, but not 100% the same. See
[What is still off](#what-is-still-off).

## Installing

| From here | To the SD card |
|---|---|
| `releases/ikacore_CV1k_pope_20261225.rbf` | `_Arcade/cores` |
| The game files (`.mra`) in `releases` | `_Arcade` |
| Your MAME ROM zips | `games/mame` |

The compiled core is named after this repository. All game files here, including the four of the original, ask for `ikacore_CV1k_pope`, so they
never start the original core.

**With both cores on one card,** the original's game files start this core too. MiSTer takes every core file whose name begins with the name in the
game file, followed by `_` or `.`, and runs the one that comes last in the alphabet. To play on the original core, take this one out of
`_Arcade/cores`.

## More games

`releases` now also has game files (MRA) for these sets:

| Game | MAME sets | Screen |
|---|---|---|
| Akai Katana | `akatana` | horizontal |
| Deathsmiles | `deathsml` | horizontal |
| Deathsmiles MegaBlack Label | `dsmbl` | horizontal |
| DoDonPachi Dai-Fukkatsu 1.5 and 1.0 | `ddpdfk`, `ddpdfk10` | vertical |
| DoDonPachi SaiDaiOuJou | `ddpsdoj` | vertical |
| Espgaluda II, three versions | `espgal2`, `espgal2a`, `espgal2b` | vertical |
| Ibara Kuro Black Label, two versions | `ibarablk`, `ibarablka` | vertical |
| Muchi Muchi Pork! | `mmpork` | vertical |
| Mushihimesama, two more versions | `mushisama`, `mushisamb` | vertical |
| Mushihimesama Futari 1.5 | `futari15` | vertical |
| Mushihimesama Futari Black Label, two versions | `futaribl`, `futariblj` | vertical |
| Pink Sweets, three more versions and the Suicide Club bootleg | `pinkswts`, `pinkswtsb`, `pinkswtsx`, `pinkswtssc` | vertical |
| Puzzle! Mushihimetama, two versions | `mushitam`, `mushitama` | horizontal |

- Games with a horizontal screen may need another rotation in the core's menu.
- In simulation, every set shows the same pictures as MAME in a short stretch of play. Only a few have been played on a real MiSTer so far.
- Not included, because there was nothing to test them with: `futari10`, `futari15a` and the 2006 `ibara`. `mmmbanc` needs a touchscreen
  and a coin hopper.

## CPU speed

These games slow down when a lot is on screen, and that is part of how they play. So the CPU must be as fast as the real one, not faster.
In [buffi's benchmark](https://buffis.com/arcade/benchmarking-cv1000-pcb-vs-mame-and-mister/), the original core is 16% off on average, and
mostly too fast.

### The timing twin

`rtl/HS3/cpu_core/cpu_gov.sv` is new. It follows the instructions that the core has finished, works out how far the real SH7709S would have
come by then, and holds the core back while it is 48 instructions ahead. It only changes the pace, never what an instruction does. Its rules:

| What the real chip does | Where from |
|---|---|
| All five stages of the pipeline move together. A step takes one clock | SH-3 manual |
| Instructions are fetched in pairs. If a load or store needs the cache in the same step, the two take turns, which costs a clock | SH-3 manual |
| An instruction that uses the value loaded right before it waits a clock, but not on top of the one above | SH-3 manual |
| A store writes the cache one step after its access. That step takes a clock longer if it has a fetch or an access of its own | Fitted |
| A taken BT or BF leaves two empty steps, other taken branches one | SH-3 manual |
| A branch target at an odd place in its pair costs a clock more. So does BRA itself | Fitted |
| The result of a 32 x 32 multiply can be read 9 clocks after its first step, of a 16 x 16 one after 1 | Fitted |
| Loading a line from RAM: 5 clocks until the bus is asked, 11 more until the wanted word is there, 6 more for the whole line. 16 more if a changed line has to make room | Bus timing from the SH7709S manual, the rest fitted |
| While a line is loading, the CPU goes on with everything that doesn't need it | Fitted |
| A store whose line isn't in the cache holds the CPU for only 4 clocks after the bus is asked | Fitted |
| A write past the cache, which is how games write their draw lists, holds the CPU for 13 clocks, a read for 20 | Fitted |

"Fitted" means that the manuals leave it open, and that this rule matches the benchmark and videos of real boards.

- The core itself has to be a little faster than the real chip for this. So its pipeline and cache got some shortcuts (`int_pipe.sv`, `cache.sv`).
- Accesses to the flash chips, the graphics chip and the sound chip take the time the bus gives them, plus a few clocks before each one.
- **Handing the bus to the graphics chip** takes 21 bus clocks, as on a real board. It was 23 (`bsc.sv`).
- **Refreshing the SDRAM module:** a 128 MB module needs more refreshing than the CV1000's memory. That cost loops that work past the cache 1-3% of
  their speed. It now waits for a pause of the CPU, and only pushes through when it is far behind (`CV1k_sdram.sv`). The longest any memory row in
  use waited in the tests was 23 ms; 64 ms are allowed.

### Results

| | Real board | Original core | This fork, simulated |
|---|---|---|---|
| CPU speed, 28 figures from the benchmark: average error | | 15.7%, simulated | 0.7%, and 3.0% at most |
| RAMP 8X8 SPR: small sprites at which 60 pictures a second are lost | 4,800 | 5,650 | 4,700 |
| RAMP CPU LOGIC: the same with moving objects | 1,503 | 1,769 | 1,503 |
| RAMP GAME: the same with a game-like mix | 1,694 | 1,715 | 1,694 |

The original core's RAMP results are from its October build on a MiSTer, as published by buffi.

Nobody plays in a demo, so it is the same on every board and can be compared with a video, frame by frame:

- The demos of 12 games, 32 minutes in all: 114,738 frames on the real boards, 114,786 in a simplified model of this core.
- Eight scenes on the edge between full and half speed, in the full simulation: 649 frames on the real boards, 669 here.

## Graphics

- **Pictures drawn onto themselves:** Pink Sweets brightens pictures that way. The core drew them four pixels at a time, so a scene in its second
  demo ran at half speed. It now runs at full speed, as on a real board (`blit_draw.sv`).
- **Reading the graphics flash** takes 25 us a page, the time in its data sheet; real boards take 20 to 27. It was 2.8 us. This matters when a game
  loads graphics during play (`CV1k_nand.sv`).

## Sound

The sound of a real Futari 1.5 board shows that the YMZ770C works in steps of 2 ms (`CV1k_ymz770c*.sv`):

- A new sound, or a stop, takes effect with the next step. Before, a new sound started at once, and a stop waited for the end of a block of 72 ms.
- The last 32 ms of the old sound die away under the new one, or into silence.
- A song's sequence works through all commands up to its next pause at once. Before, it took one sample per command.
- Volume and position change with each step. This one is an assumption; it can't be heard in the video.

## Settings chip

The RTC-9701JE answers "busy" for 5 ms while it stores a word, and for the last 7.8 ms of every second (`CV1k_rtc9701.sv`). Ibara, Ibara Kuro,
Muchi Muchi Pork and Pink Sweets read its clock in every frame, and wait while it is busy. This is from the chip's manual only; no measurement
of a real board confirms it yet.

## Bugs fixed

The original core has these too:

| Bug | File |
|---|---|
| The CPU could hang if the instruction behind a TRAPA accesses memory | `int_pipe.sv` |
| AND.B, OR.B and XOR.B on memory went past the cache, which is right only for TAS.B, and left an old value in it | `int_pipe.sv` |
| STC SR right behind an instruction that sets the T flag stored the old T | `int_pipe.sv` |
| If a sound started in the same clock in which the chip stored a byte for that voice, the new address was lost and the voice played the wrong data until its end. In Deathsmiles this garbled a whole part of a song | `CV1k_ymz770c_rom_frontend.sv` |
| The slow drawing in Pink Sweets, see "Graphics" | `blit_draw.sv` |

No game seems to depend on the three CPU bugs.

Found, but not changed: the bus controller lets a flash or I/O access overlap the start of a memory refresh (`bsc.sv`). It is rare, and was
harmless in all tests.

## Switching it off

The timing changes are parameters at the top of `rtl/ikacore_CV1k.sv`. 0 gives the original behaviour:

| Parameter | Set to | What it does |
|---|---|---|
| `CPU_GOV` | 1 | The timing twin |
| `CPU_FETCH_HIT`, `CPU_DATA_HIT`, `CPU_ST_ACK`, `CPU_PR_FWD`, `CPU_MUL_EARLY` | 1 | The shortcuts that the twin needs. `CPU_ST_ACK` also holds the fix for AND.B, OR.B and XOR.B |
| `CPU_NC_LAT`, `CPU_NC_LAT_I`, `CPU_NC_LAT_ALL` | 8, 10, 1 | Clocks before a read past the cache, before such an instruction fetch, and the same for the flash, graphics and sound chips |
| `CPU_BREQ_FALL` | 1 | Handing the bus to the graphics chip in 21 bus clocks |
| `HOLD_QUIET` | 48 | Clocks without a memory access before the SDRAM module's extra refresh |
| `NAND_T_R` | 2560 | Shortest page read of the graphics flash, in clocks (25 us) |
| `RTC_BUSY` | 1 | The settings chip's busy times |
| `SND_STEP_2MS` | 1 | The sound chip's 2 ms steps |

Switch all the `CPU_` ones off together: without the twin, the shortcuts make the CPU even faster than the original. The other bug fixes are always on.

## What is still off

- **Mushihimesama Futari 1.5:** the three heaviest scenes of the second demo take 330 frames instead of the real board's 319.
- **Muchi Muchi Pork:** the first title screen is 11 frames (1.3%) shorter than on a real board.
- **Many small sprites:** the benchmark loses 60 pictures a second at 4,700 objects instead of 4,800.
- **Writing to the graphics flash** takes no time; a real chip needs 0.3 to 0.7 ms a page. No game wrote to it in the tests.
- **During play,** slowdown could only be judged by eye. The comparisons above are all demos and benchmark screens.
- **Old save states** from the original core were not tried with this one.
- **Quartus's worst-case timing** isn't met, as in the original (see "Building").

## How it was tested

On a Verilator simulation of the whole core with its own memory models, which isn't part of this repository:

- **CPU:** all 122 tests of the HS3 testbench pass, with the options on and off. 60 random programs of about 300,000 instructions each give the same
  results as a simple model without timing.
- **Drawing:** 104 random draw lists leave the same pixels as in the original core.
- **Pictures:** every set was compared with MAME, and so were 38 busy or loading scenes. In 30 of these every picture matches. The others differ for
  known reasons; for example, MAME doesn't send the interrupt for a finished drawing. MAME was never used to judge timing.
- **Sound:** all 2,669 sounds of these games are within 1 of 65,536 levels of a model of the chip. Its decoding comes from MAME, its timing from a
  real board.
- **Save states:** four games, saved during play and loaded again, repeat the same pictures.

## Files

| File | Change |
|---|---|
| `rtl/HS3/cpu_core/cpu_gov.sv` | New: the timing twin |
| `rtl/HS3/cpu_core/cpu_core.sv` | Connects the twin |
| `rtl/HS3/cpu_core/int_pipe.sv`, `int_pipe_pkg.sv` | Shortcuts, the three CPU bug fixes, and what the twin needs to know |
| `rtl/HS3/cpu_core/cache.sv`, `cpu_bus_if.sv` | Shortcuts, and the clocks before an access past the cache |
| `rtl/HS3/peri/bsc.sv`, `ibus_arb.sv` | Bus handover; tell the twin when the bus is taken |
| `rtl/HS3/HS3.sv`, `rtl/ikacore_CV1k.sv` | The parameters |
| `rtl/CV1k_blit/blit_draw.sv` | Pictures drawn onto themselves |
| `rtl/CV1k_nand.sv` | Page read time |
| `rtl/CV1k_rtc9701.sv` | Busy times |
| `rtl/CV1k_sdram.sv` | The refresh waits for a pause |
| `rtl/CV1k_ymz/CV1k_ymz770c.sv`, `_control.sv`, `_decoder.sv` | Steps of 2 ms |
| `rtl/CV1k_ymz/CV1k_ymz770c_rom_frontend.sv` | The garbled sound |
| `files.qip` | Adds `cpu_gov.sv` |
| `ikacore_CV1k.qsf` | Fitter seed 2 instead of 4 |
| `releases/` | The new game files, and the compiled core `ikacore_CV1k_pope_20261225.rbf`. The four game files of the original name this repository and its core |

## Building

Quartus Prime Lite 17.0.2, as for the original. Quartus still writes the core to `output_files/ikacore_CV1k.rbf`. Rename it to
`ikacore_CV1k_pope_<date>.rbf`, with the date as in 20261225, or the game files won't find it.

`releases/ikacore_CV1k_pope_20261225.rbf` was built from this source with fitter seed 2, which is now the project's setting. With seed 4 it ended in
a hold violation, and such a build may not work at all. So look at the hold slack after compiling: if it is negative, try another seed.

| | Original, seed 4 | This fork, seed 2: the best of six |
|---|---|---|
| Logic (ALMs), of 41,910 | 33,102 | 34,220 (82%) |
| RAM blocks, of 553 | 355 | 356 |
| DSP blocks, of 112 | 76 | 76 |
| CPU and SDRAM clock, 102.4 MHz: worst setup slack | -4.6 ns | -4.5 ns |
| Blitter and DDR3 clock, 153.6 MHz: worst setup slack | -3.3 ns | -2.2 ns |

If Quartus crashes in the fitter, run it with one processor (`quartus_fit --parallel=1`). That helped here.

## Sources and thanks

- Raki (ika-musume) for the core and the SH-3.
- buffi for the [benchmark](https://buffis.com/arcade/benchmarking-cv1000-pcb-vs-mame-and-mister/), run on a real board and on a MiSTer, for the
  research on [slowdown](https://buffis.com/research/cv1000-cpu-slowdown-investigated/),
  [timing](https://buffis.com/research/cv1000-video-timings/) and the
  [blitter](https://cave.buffis.com/docs/CV1000_Blitter_Research_by_buffi.pdf), and for the
  [sound of a real Futari 1.5 board](https://www.youtube.com/watch?v=2B6s3fFMsv0).
- The YouTube channel CAVE PCB for its videos of real boards.
- The MAME developers. MAME served to check pictures, game logic and sound decoding.
- The manuals of the SH-3, the SH7709S and the RTC-9701JE, and the data sheet of the K9F1G08U0M flash.

## Licence

As in the original: GPL v2 (`LICENSE`), and BSD 2-Clause for `rtl/HS3`, which includes the new `cpu_gov.sv`.
