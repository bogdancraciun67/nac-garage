# Garage

**An app of its own on the Peugeot NAC Wave 4 screen, in the car's own look.** It shows what the car knows but keeps to itself: energy used and won back, every drive, the 12 V battery, temperatures, sprint times. It also switches and adjusts your [nac_unchained](https://github.com/Omelnyk55/nac_unchained) mods from the driver's seat.

- One more tile under **Applications › Vehicle Apps**. No coding.
- It sends nothing to the car. It reads the messages that the head unit receives anyway.
- No file of Peugeot's is changed. Garage's pages are laid over the originals only while the NAC runs, and it can be taken off completely.

![The start page of Garage](pictures/start.png)

> [!WARNING]
> Only for **NAC Wave 4 with firmware 44.07.33.32**, and only for a **Peugeot 508 Hybrid** or an **e-2008**. On any other firmware the installer stops and changes nothing.
> You need root access to your head unit. You do this at your own risk, there is no warranty. This project has nothing to do with Peugeot or Stellantis.

## Tested on

| Car | In the car | On the PC only |
|---|---|---|
| **508 Hybrid** (2020, 10-inch screen, VisioPark 2) | since 27 December 2026: Garage 1.8, nac_unchained 01, 03, 05, 06 and 09, mod 28 | Garage 1.9 |
| **e-2008** (2021, VisioPark 1) | nac_unchained 01, 03, 05, 06 and 08 | Garage 1.9 |

1.9 differs from 1.8 only in the *Mods* pages and the two scripts behind them: it can also move the cluster map of nac_unchained 2.0. If you want exactly what runs in our 508, install 1.8 (`.\garage.cmd 508 install 1.8`) and take nac_unchained at commit `243e08b` ([ZIP](https://github.com/Omelnyk55/nac_unchained/archive/243e08b.zip)), the last state before release 2.0.

## Your car isn't listed? Help me to add it

Do you have a **petrol, diesel or other hybrid or electric** car with NAC Wave 4 and root access? Record one normal drive with a small script that only reads, and send me the file. With it I can improve Garage and extend it to more cars: **[how to do it](car-info/README.md)** ([ZIP](car-info/Garage-car-info.zip)).

## What it shows

The pages below are the real ones, drawn by the car's original software in an emulated head unit on a PC. The live values are recordings from the 508. The older drives, the prices and the sprint times are examples, so that the lists aren't empty.

### Drives

| | |
|---|---|
| ![Now](pictures/now.png) **Now:** what is being used, live, with the highest and lowest value. Below it the whole drive, minute by minute | ![Winning back](pictures/now-winning-back.png) **Foot off the pedal:** the bar turns green, energy flows back into the battery |
| ![Petrol engine](pictures/now-petrol.png) **Petrol engine on:** the car's own percentage, and the petrol. No kW that the car doesn't tell | ![This drive](pictures/this-drive.png) **This drive:** energy, share won back, electric km, petrol, cost |
| ![Last drives](pictures/last-drives.png) **Last drives:** every drive is kept on the NAC, without a phone or laptop | ![History](pictures/history-year.png) **History:** by month and by year |

### My car, 12 V and Sport

| | |
|---|---|
| ![Overview](pictures/overview.png) **Overview:** each value at the part it belongs to | ![Battery](pictures/battery.png) **Battery:** charge, range, drive mode, eSave |
| ![12 V battery](pictures/12v-battery.png) **12 V battery:** with its lowest and highest value since the start | ![Sport](pictures/sport.png) **Sport:** 0–50, 0–100, 80–120, ¼ and ½ mile. The clock starts by itself. Only for closed roads |

The two **Massage** tiles open the car's own massage page of that seat with one tap (508).

"≈" means calculated, "≥" means that the car's own scale ended there, and "--" means that the car doesn't send this value.

### Mods and settings

| | |
|---|---|
| ![Mods](pictures/mods.png) **Mods:** a switch for each mod. After the restart Garage asks "Keep this change?". Without a yes, everything is as before from the next start on | ![Map height](pictures/map-height.png) **Adjust:** the phone's map in the cluster sits too low? One slider moves it up |
| ![Mod 28](pictures/adjust-28.png) **Adjust, mod 28:** the wide camera of the 508 | ![Settings](pictures/settings.png) **Settings:** prices, currency, recording on or off |

## What belongs together

Garage works alone, but then the page *Mods* has nothing to switch: it lists every mod as "Not installed". For all of it you need these parts, **in this order**:

| | Part | What it is for | From |
|---|---|---|---|
| 1 | **open-my-nac** | root access and SSH. Everything else needs it | [ludwig-v/open-my-nac](https://github.com/ludwig-v/open-my-nac) |
| 2 | **nac_unchained** | the mods that Garage switches and adjusts: full-screen Android Auto and CarPlay, the phone's map in the cluster, themes and more | [Omelnyk55/nac_unchained](https://github.com/Omelnyk55/nac_unchained) |
| 3 | **mod 28, VP2 Camera** | the camera on the whole screen for cars with **VisioPark 2** (front **and** rear camera), like the 508. Its picture comes from better_camera | [vp2-camera](vp2-camera/README.md) in this repository, and [smeukinou/AugmentedNacWave4](https://github.com/smeukinou/AugmentedNacWave4) |
| 4 | **Garage** | this app | [garage](garage) in this repository |

**Which camera mod?** Only a rear camera (VisioPark 1, for example the e-2008): mod **08** of nac_unchained. Front and rear camera (VisioPark 2, for example the 508): mod **28**. Never both. Each installer refuses the wrong car, 08 since release 2.0 of nac_unchained.

nac_unchained's author warns against mixing mods of different authors, and is right. Mod 28 is **not** part of nac_unchained. If it makes trouble, write [here](../../issues), not to Omelnyk55 or smeukinou.

## Installation

### Before you start

- A Windows PC with [Python 3](https://www.python.org/downloads/). Windows brings `ssh` and `scp` itself.
- An ESP32-S3 board and a USB **data** cable, for step 1.
- Check the firmware on the NAC's system information page: it must say **44.07.33.32**.
- Park outdoors, select P, put the parking brake on, switch to READY. Unplug the phone from the NAC.
- **Do one step per day** and drive a little in between. If something goes wrong, you know what it was.

To restart the NAC, hold the volume knob for 15 to 20 seconds, until the screen goes dark. Then touch nothing for two minutes.

### Step 1: root access

Follow the instructions of [open-my-nac](https://github.com/ludwig-v/open-my-nac). After that the PC joins the board's Wi-Fi, and this gives you a prompt:

```
ssh root@192.168.4.2
```

The board's status page (`http://192.168.4.1`) shows the address of the NAC. If it is another one, use that, and tell Garage's commands about it: `$env:NAC_ADDRESS = "192.168.4.3"`.

**From now on your NAC is an open Linux computer.** Keep it off public Wi-Fi, and unplug the board and restart the NAC after each session.

### Step 2: a backup

Download this repository (**Code › Download ZIP**) and unpack it. In PowerShell, in its folder:

```
.\tools\nac-probe-kit\probe.cmd 508 backup
```

For the other car write `e2008` instead of `508`, here and in all commands below. This only reads. Garage recognises your NAC by this backup and refuses to work without one that is newer than 14 days. **It holds passwords and the identity of your car: never post it.**

### Step 3: the mods

Follow the [instructions of nac_unchained](https://github.com/Omelnyk55/nac_unchained#installation) and choose the mods you want. In our 508 run 01, 03, 05, 06 and 09. Restart, and try them.

Leave the folder `/var/temp/NAC_UNCHAINED` on the NAC: step 4 needs it.

### Step 4: mod 28, only with VisioPark 2

1. Complete the mod on the PC. The script fetches better_camera from its author's repository and checks every file:
   ```
   python vp2-camera\get_better_camera.py
   ```
2. Copy it beside the other mods:
   ```
   scp -r vp2-camera\28_VP2_Camera root@192.168.4.2:/var/temp/NAC_UNCHAINED/
   ```
3. Show the camera once (reverse gear, foot on the brake), so that the installer sees which camera the car has. Then:
   ```
   ssh root@192.168.4.2
   cd /var/temp/NAC_UNCHAINED
   sh 28_VP2_Camera/install.sh
   ```
4. Restart the NAC. Pressing the **Car** key twice opens the front camera.

More about it: [vp2-camera/README.md](vp2-camera/README.md).

### Step 5: Garage

```
cd garage
.\garage.cmd 508 status
.\garage.cmd 508 install
.\garage.cmd 508 rescue on
```

Restart the NAC. This is a **trial start**: look at **Applications › Vehicle Apps › Garage** and leave the NAC on for at least two minutes. If you like it:

```
.\garage.cmd 508 on
```

Without this `on`, the next start is without Garage again.

### Step 6: switch on the mod switches, Sport and Settings

These four parts come switched off. In the folder you unpacked there is now a file `508\garage.conf`; `install` has made it. Open it and change what you want:

```
sport=on
settings=on
switches=on
adjust=on
```

`switches` is for the switches on the page *Mods*, `adjust` for the page *Adjust*. Then send the file:

```
.\garage.cmd 508 settings
```

Open Garage again. That's all.

## If something goes wrong

| If … | then … |
|---|---|
| the screen stays black | hold the volume knob until the NAC restarts. After two bad starts in a row the recovery switches Garage off, after three all mods too. This needs `rescue on` from step 5 |
| one of the car's programs crashes while Garage is on | Garage's pages disappear at once. The second time in a row Garage stays off |
| a mod you have changed does harm | the start after the next one is without the change, by itself |
| you want back what the recovery switched off | `.\garage.cmd 508 rescue undo` |
| mod 28 crashes | it switches itself off, and the camera is Peugeot's own again |

![A test on the PC: mod 28 was made to crash and has switched itself off](pictures/mods-28.png)

*A test on the PC: mod 28 was made to crash, switched itself off and says why.*

What no software on the NAC can help with is a NAC that doesn't start at all. For that case you need the factory firmware on a USB stick. Think about how you would get one before you begin.

## Commands

In the folder `garage`. `try`, `install`, `back` and `uninstall` say what they will do and ask first.

| Command | What it does |
|---|---|
| `.\garage.cmd 508 status` | what is there and how it is doing. Reads only |
| `.\garage.cmd 508 try` | shows Garage from the NAC's memory. Gone after a restart |
| `.\garage.cmd 508 install` | keeps it on the NAC. The next start is a trial start |
| `.\garage.cmd 508 on` / `off` | for good / without Garage from now on |
| `.\garage.cmd 508 settings` | sends `508\garage.conf` |
| `.\garage.cmd 508 data` | copies your drives to `508\garage-data` |
| `.\garage.cmd 508 back` | the version before this one again, with all drives |
| `.\garage.cmd 508 rescue` | what the recovery has counted. `rescue on`, `watch` or `off` sets it |

## Taking it off again

- **Garage:** `.\garage.cmd 508 uninstall`, with `all` behind it also the kept drives. Then restart the NAC.
- **Mod 28:** on the NAC `sh /var/temp/NAC_UNCHAINED/28_VP2_Camera/uninstall.sh`, then restart.
- **The other mods:** `uninstall-all.sh` of nac_unchained.

## Good to know

- The 508 never sends the battery's power in kW. Garage calculates "≈ kW" from the car's own power gauge, for driving only, without heating. With the petrol engine on it stays in %.
- The e-2008's split into heating, climate and driving is calculated too, and was only tested with simulated drives.
- Your drives stay on the NAC. Garage doesn't use the internet and sends nothing anywhere.
- The pages are in English, whatever language the NAC speaks.
- After a new release of nac_unchained, Garage lists mods it doesn't know yet, but doesn't change them.

## Found a problem?

Open an [issue](../../issues) with your car, the firmware, the output of `.\garage.cmd 508 status` and a photo of the screen. Please no backups, no VIN and no logs you haven't read yourself.

## For developers

| Folder | What is in it |
|---|---|
| `garage/car` | what goes onto the NAC: pages (QML), the reader, start scripts, the recovery |
| `garage/reader` | source of the reader (C). `garage/tools/build.sh` compiles it with zig |
| `garage/tools` | `garage.py`, which is behind `garage.cmd`, and `make_pages.py`, which adds the tile to a copy of your NAC's own page |
| `garage/versions` | the version before, for `back` |
| `garage/tests` | tests without a car: `node pages_test.js`, `python -X utf8 laptop_test.py`, `python -X utf8 laptop_run_test.py`, `bash rescue_test.sh`. The last two need Git for Windows |
| `vp2-camera` | mod 28 |

There is no file of Peugeot's in this repository. Your PC makes the changed page from your own NAC's files, and only if their checksums are those of firmware 44.07.33.32.

## Credits

This app stands on the work of others:

- **[open-my-nac](https://github.com/ludwig-v/open-my-nac)** by ludwig-v, after the first work of [jcmfernandes](https://github.com/jcmfernandes/psa-nac-usbserial-overflow): root access, without which there would be none of this. Also his [firmware research](https://github.com/ludwig-v/psa-nac-firmware-reverse-engineering).
- **[nac_unchained](https://github.com/Omelnyk55/nac_unchained)** by Omelnyk55: the mods that Garage switches and adjusts, and the framework that mod 28 plugs into.
- **[AugmentedNacWave4](https://github.com/smeukinou/AugmentedNacWave4)** by smeukinou: better_camera, which draws the picture of mod 28.
- **[nachmi](https://github.com/RWL-Dittrich/nachmi)** by RWL-Dittrich: showed that own native pages are possible on this NAC.
- **[psa-nac-toolbox](https://github.com/morcibacsi/psa-nac-toolbox)** by morcibacsi: how to read the car's messages on the NAC and open its own screens.
- **[PSA-RE](https://github.com/prototux/PSA-RE)** by prototux and others (Apache 2.0): the meaning of several of these messages.
- **[psa_NAC-emulator](https://github.com/mxtpasontop/psa_NAC-emulator)** by mxtpasontop: the emulated NAC in which Garage was tested and these pictures were made.
- The 508 owners in [this thread](https://github.com/Omelnyk55/nac_unchained/issues/28), for the height of the map in the cluster.

No code of these projects is in this repository. If you like Garage, give them a star too.

**Who made it:** the ideas, the two cars and every test in them are [bogdancraciun67](https://github.com/bogdancraciun67)'s. The code, the tests on the PC and this page were written by [Claude Code](https://claude.com/claude-code), Anthropic's coding assistant.

## Licence

[PolyForm Noncommercial 1.0.0](LICENSE), the same as nac_unchained: free for your own car, study and hobby, not for sale.

The licence doesn't cover the projects above, which have their own, or anything of Peugeot's. The pictures show Garage inside the car's own interface; that interface and the drawing of the car belong to their owners.
