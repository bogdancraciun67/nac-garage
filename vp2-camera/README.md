# Mod 28: VP2 Camera

The camera on the whole 1920 × 720 screen, sharper, for cars with **VisioPark 2** (front and rear camera) and firmware **44.07.33.32**. Pressing the **Car** key twice opens the front camera.

The picture is the work of smeukinou: [better_camera](https://github.com/smeukinou/AugmentedNacWave4/tree/main/better_camera). This folder makes it a mod that installs, switches and removes like those of [nac_unchained](https://github.com/Omelnyk55/nac_unchained), and that switches itself off when something goes wrong. It is not part of nac_unchained.

It runs in our 508 Hybrid since 27 December 2026, beside mods 01, 03, 05, 06 and 09 of nac_unchained at commit `243e08b`, the last state before release 2.0. Beside release 2.0 it was tested on the PC, with 01, 03, 05, 06 and 10, but in no car yet.

## Installation

better_camera has no licence, so its files are not in this repository. `get_better_camera.py` fetches them from the author, always the version that was tested here, and compares every file with its checksum.

```
python get_better_camera.py
scp -r 28_VP2_Camera root@192.168.4.2:/var/temp/NAC_UNCHAINED/
```

Then on the NAC, after you have shown the camera once (reverse gear, foot on the brake):

```
cd /var/temp/NAC_UNCHAINED
sh 28_VP2_Camera/install.sh
```

Restart the NAC. The installer changes nothing and says why if the car has VisioPark 1, if mod 08 or better_camera's own installation is there, or if a file isn't the one it knows.

## Settings

In Garage under *Mods › Adjust*, or in the line `WORDS="..."` of `/opt/nac-unchained/features/28-vp2-camera/config`. The file explains every word. They count from the next restart. With a wrong word the camera stays Peugeot's own.

## When it switches itself off

- after 2 crashes in one run of the NAC,
- after one crash in each of 2 starts in a row,
- after 3 starts in a row that were not good,
- after **2 restarts in a row with the volume knob**. That is the way out of a frozen camera without a PC. It also counts if both starts were fine.

Then the camera is Peugeot's own. This says why:

```
sh /opt/nac-unchained/features/28-vp2-camera/feature-apply.sh --status
```

For a new try, switch it off and on in Garage, or run `install.sh` again.

## Taking it off

```
sh /var/temp/NAC_UNCHAINED/28_VP2_Camera/uninstall.sh
```

Restart the NAC. `check-clean.sh` then shows whether anything is left. No file of Peugeot's was changed.
