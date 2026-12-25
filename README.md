# CV1000 for MiSTer
Cave CV1000-B compatible core for MiSTer FPGA

**This is a fork** of [ika-musume/ikacore_CV1k](https://github.com/ika-musume/ikacore_CV1k). It supports more CV1000 games, and
brings the timing closer to a real board and fixes some bugs.
The timing was adjusted using Buffi's SH3 benchmark tool, observations using various PCB footage available online, and the SH3's 
reference manuals.

[CHANGES.md](CHANGES.md) lists what changed and what is still off.

DISCLOSURE: The work done on this fork was heavily assisted with AI tools.

The compiled core is `releases/ikacore_CV1k_pope_20261225.rbf`, and the .mra game files in `releases`. 
Place the > `ikacore_CV1k_pope_20261225.rbf` file in the `/_Arcade/cores/` folder, and the *.mra files in `/_Arcade/`. 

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



BELLOW IS THE ORIGINAL README.MD



## Features
* SH-3 CPU, blitter and YMZ770C sound all in FPGA
* blitter state machine is rebuilt from the original FPGA bitstream, so drawing timing is same as real board
* NVRAM save (high score etc.)
* save state (2 slots)
* screen rotation (HDMI only), 180 flip
* adjustable H/V position for analog video

## Requirement
* SDRAM module is need

## Games
Currently only these games are released. Others are WIP.
* Ibara
* Mushihimesama
* DoDonPachi Dai-Fukkatsu Black Label
* Pink Sweets: Ibara Sorekara

Put the MAME rom zip in `games/mame` and use mra file in `releases` folder.

## WIP
* cycle-accurate SH-3 core, current one is not exact timing yet
* other CV1000 games

## License
* Copyright (c) 2026, Raki
* GPL v2, see `LICENSE`
* only `rtl/HS3` (SH-3 core) is BSD 2-Clause, see `rtl/HS3/LICENSE`

## Credits
* Special thanks to:
  jockel, TheJususFish, buffi, and MiSTer FPGA discord CV1k channel members
* Thanks to my Patrons:

```text
Taesu Jun / type78 / Taehyun Kim / Skutis / Hard Rich / man cave gamer /
Federico D'Achille / Paolo Pisati / Joost Peters / Andrea Babich / Amosfear /
Filip Kindt / Connor Stevens / Andrea Bogazzi / Richard Eng / Dave Nice /
marumusisan / Juan Carlos Pastor (Denymetanol) / wwark / Allen Tipper /
Bitmap Bureau / Cory Stargel / FPGA Mister cores (and not only) improver /
Alexander Facchini / Richard Simpson / Owlnonymous / Adrian / Martin /
David Moylan / Johan Sjöstrand / Nicolas VAILLANT / Adrian Vargerson / 태근 박 /
xDagmaRx / Jinyeolkim / Ketafuki / Martin Donlon / neon / Tetra / H SLaSH /
herzmx / rtw / Travis Goodspeed / hicom150 / H. P. / Pablo Fernandez /
Magnus Pfeffer / Alan Roth / ronalvel . / Kyunghoon Jung / Dan Doyle / Buenia /
Daniel Bauza / JSwan / Trifle / Mike Chapa / Philippe Depre / GameOver / てまりあ /
Jan Paul / Tim Caution / Alexander Upton / Super NES / Darren Chell /
Tymour Azzam / Zichio / soniccd123 / Fender / Pat Jones / The Collector /
Pezz82 / Daniel Lugo / TheJesusFish / Gary Nicholson / Dr. Manga / Diego /
F. Aragon / ShootTheCore / brad / Anders Rensberg / Michele Fornasini /
Chris Reynolds / Aurelio Marignoni / Kevin Bunch / playthatbeat / OldManBog /
Sukh / Pons Cremator / katsuemon z80 / Robert Dickenson / Doug Kelly /
Josh Yates-Walker / jklax / Porkchop Express's Test-o-rama / Jockel /
Damon Brenner / Ryne Weiss / ElizabethNoir / richard thompson / Tourniquet /
Scott Dowdle / Mat Azel / blktiger / Alex The Magical Cat / JohnnyEcho /
Adam Schatkowski / ganondork / Edd Horse / NeoCverA / Victor Lindo / vkn9790 /
John Jimenez / Grant McNaught / Adam Kessell / S1nharvest / CoinopFL / Zakk /
neogeo567 / Arkretro / Brett Smith / Silvio Samadelli / invzim / James /
Alex J Panchen / indigotrance / Humbler / Christian Diego / KA / PipoBimbo /
hyp36rmax / pxa / Niko / KrzysFR / NeonDaggerGames / Malento / AlfEightyOne /
yuri / yoann garcia / msx / James Sturgeon / Lance Bohy / b0ink / Jordi Ros /
wabbylegs / Grégori FIACRE / AmanoJacu / Charles Dreiss / kntain / Danny Lo /
moji / Sagat Steiner / Bruno Silva / Michael De Lima / Jason Baker /
Captain Atom / Scootang / Henk Nieborg / Michael Mcconkey / mlc4050 /
Chris Unwin / Giovanni Brullo / rester159 / William Mendoza / Erkka Vastamaa /
Paul B / Justin McMorris / MiSTer Vibe Cores / Anthony Bracchi / Juan Luis /
Peter Davis / Chris Patterson / Avance Logico / Guillermo Tunon / Fidel Rubio /
Hermann Guenther / Taobis / EDDY / Thomas Straub / Gareth Hibling /
Corigan Reisen / Mark Gil / DRI374 / Dan Avedikian / Matt McCarthy /
Fredrik Myhrberg / megatron_p_38 / now_its_dark / Zai / Geist / clognet /
Henry R / 규확 이 / michael kilpert / armadillon / DeDenjin / Michael Burke /
Christopher Babishoff / Ark bord / Joshua Yuan / Oisin McGovern / ethebubbeth /
Mr David Rolling / springah / niknak / WIZZYWARZ / Hayden Fallek / Bumpersam /
Klat / gabe castro / Alexander Bashkirov / Jeffrey Young / Jemael David /
James Stopps / Isy Weinburg / Ryan / Aaron / Roland Gibbs / The Dragon's Den /
TimeWarpGamer / g.smoke / Stryder Vip / Brandonn Hembree / Casey M /
Rick Lindeman / Or Bitton / tomreagan / angel_killah / Kieran Gee /
JPS (RetroFPGA) / Alessandro Gulli / JASON GROVE / Allan Jacobi / TheGeez /
Phil Piwonka / LaserDiscord / LDigital / Jason Adams / Franzen / ojwales / Ben /
Jason Ladao / Chris Delvecchio / Meanderthal / albertprime / C M / yoaarond /
misterDo! / Chris23235 / Matt Nitchie / SNKFightFan / David Becerro Recio /
KoncadeGaming / Karl Lurman / artdamage / XJR9000 / Derek Ferron /
Ethan Huskins / Malcolm Riedlinger / james smith / Masked Ninja / legendre /
Jose Francisco / Kyle Lester / AlienPDX / Sam Savell / Mando5 / Curt Dittmer /
Sampo Peltonen / Pedro Tropas / BabaYaga326 / kikokul / Martin Seibert /
sinyeol / Jacob Grimm / Victorinox / phillai / Patrick A. / ExplodeProcessing /
Aldo De Luca / Wildwuerger / scalliano / Samuel Rabin / adam / worstJago /
Peter Robinson / tpz / Adam Leslie / Akai Futari / Alex Mandic / Stuart D /
G. Rifter / David McKean / Alec Peden / Eric Buettner / Stefan Fuerle /
Bruno Vilela / Mickaël / 병덕 최 / Sam / Manuel Fernández Martínez / TJ B / Syro /
Nutttrageous / Consorcio Larreynaga / João Ricardo Monteiro / Cave Hermit /
Mathieu BELLAIZE / Marco Antonio Soto Hernández / Proswell / Old and Grumpy /
uberyoji / Koalabear / fierman / Maverick Hunter / Fabien hache / kernelchagi /
lotiobob / Mushroom Samurai / Paul Levering / Stephen Binns / Keren Aarons /
Roger Moseley / Bazal68k / 앤 쥬 / Fro / ppj / MICAH WINE / 345676211673345 /
Zhang Haikuan / Chad Robinson / Andrew Leitch / Toney M / Lauri Rantakari /
Madgid / ntg / EightBit / Cesar Jimenez / Rubberbaby Buggybumpers /
poorly-written-protagonist / matthew hutchinson / Johann Reimchen / Card.L /
ホボ さん / Kaiden / nanashi / Cameron Sampson / VicViper91 / Guy B /
sebastien griss / Ex_Mosquito / Greg Dakin / Joshua Herbert Welby /
Rickie Sherman / Luc JOLY / it290 / Logan Powers / RetroJam / Brandon Guerra /
Eetu Alastalo / Krytron / MIngo-ibli / Mats Johansson / Bryan G / Ameen Harun /
Eric Houchin / Chris Turczynskyj / Nesfreak / PepcidPapi / Tamas Fabian /
Chris Huff / José Ramón Calvente Castillo / Alex / ちん かの / antonino amodeo /
Minhwa Jeong / Johan Forslin / Laurie / Chris Moon / Richard Determann /
Carlos Lobato / David Jensen / Carlos Morales / Le Sprat / Michael Rea /
Humanoide70 / FART TAX / ElectricLemonaid / Steph / Joseph Milazzo /
Kirk Shepherd / # RetroRulez / Pepin Woolcock / HN.FAKA / Stuart Layton /
Aldo Martinez / Jose Luis Vizcaino Hermosilla / Dan Holta / Mario Pilato /
Sunken / villainmarks / Allie / Robin / Seungho, Chae /
Roberto Alvarez Salvatierra / Mr.Tie / Syrox / brodequinTheLonelyPoet /
Thomas Frauenknecht / Manuel Gomez Grande / Mikael Le Baron / Alex Kraft /
Hardyhell / Linus Hagman / Paul Cox / My Perfect Console with Simon Parkin /
Dr. Octagon / kerobaros / Davis Young / scowsh / Reed Carter / Firehawke /
Cody Hill / Lakhdar Omar / Bjorn Kempen / NEIL TATE / dpful / erlsh /
stephen piskor / Samuel / Neon_Ghost22 / John Flop / Scanline City /
Edgard Damiani / Richard Head / A D / Dr_Meat / Gabe / Joe Tassone / Liam Kaye /
Porieux / Bad Parenting / RocksteadyDK / Kevin Mackett / Diego Arévalo /
famitsu1 / P0dcastFiend / Diego Badano / Stephen Baker / Phil Williams / 真仁 高谷 /
OK / Daniel Navas / profoundsadness / the bootcamp /
The man known simply as 'Dave Heaton' / Jan Schneider / RaoulJuke /
Jeffrey Skube / mistakenot / Ghrit Noisiri / Only1eKo / Alexander Moon /
Tuga 23 / Burb ruee / Cat-Pat
```
