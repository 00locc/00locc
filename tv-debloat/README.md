# TV Debloat

Remove ads, tracking and bloatware from your TV and make it feel faster.

- **Android TV, Google TV and Fire TV:** full cleanup with `tv-debloat.sh` (this folder).
- **Samsung, LG, Roku, Vizio and others:** these can't be modified, but you can still block most ads. See [Other TVs](#other-tvs) at the bottom.

Nothing here roots or permanently modifies the TV. Apps are only *turned off* for your user, and every app or setting changed is logged, so `./tv-debloat.sh restore` puts them back. The exceptions are `boost` and the cache clearing and app optimising in `speed`: those aren't logged, and `restore` doesn't undo them. A factory reset also undoes everything.

---

## 1. Turn on debugging on the TV

**Android TV / Google TV** (Sony, TCL, Hisense, Philips, Xiaomi, Chromecast with Google TV, Nvidia Shield)
1. Settings → System → About (on some TVs: Device Preferences → About).
2. Scroll to **Build** (sometimes called *Android TV OS build*) and click it **7 times** until it says "You are now a developer".
3. Go back → **Developer options** → turn on **USB debugging** (and **Network debugging** / **ADB over network** if your TV lists it).
4. Find the TV's IP address: Settings → Network & Internet → your Wi-Fi network.

**Fire TV**
1. Settings → My Fire TV → About → click your device name **7 times**.
2. Back → **Developer options** → turn on **ADB debugging**.
3. Find the IP address: Settings → My Fire TV → About → Network.

## 2. Install ADB on your computer

The computer must be on the **same Wi-Fi** as the TV.

| Computer | Install |
|---|---|
| Mac | `brew install android-platform-tools` |
| Windows | `winget install Google.PlatformTools`, then run the script from **Git Bash** or **WSL** |
| Linux | `sudo apt install adb` (or your distro's equivalent) |

Or download [platform-tools](https://developer.android.com/tools/releases/platform-tools) directly.

## 3. Run it

```bash
cd tv-debloat
./tv-debloat.sh connect 192.168.1.42   # your TV's IP. Approve the prompt on the TV, tick "Always allow"
./tv-debloat.sh scan                   # see what's on the TV. Changes nothing
./tv-debloat.sh clean                  # turn off ads, tracking and bloat (asks before doing anything)
./tv-debloat.sh speed                  # snappier menus, clear caches, optimise apps
./tv-debloat.sh adblock                # block ad servers for the whole TV
./tv-debloat.sh reboot
```

Or do the clean, speed, boost and adblock steps in one go: `./tv-debloat.sh all`.

### Commands

| Command | What it does |
|---|---|
| `connect <ip>` | Connects over Wi-Fi and remembers the TV |
| `info` | Model, Android version, number of apps, free memory |
| `scan` | Lists bloat found on *this* TV, plus other suspicious apps (things with "ads", "promo", "analytics" etc. in the name) |
| `clean` | Turns off everything in the **safe** list. Add `--dry-run` to preview, `--yes` to skip the question |
| `clean --extra` | Also turns off **optional** features: voice assistant, Chromecast, screensavers and so on. Check `scan` first, since you may use some of these |
| `speed` | Animations at 0.5x. `speed --off` turns them off completely, `speed --reset` returns to normal |
| `boost` | Pre-compiles your streaming apps (ARVIO, Nuvio, Stremio, listed in `lists/boost.txt`) so they stop lagging, then frees memory. Takes a few minutes per app, so don't run it while watching. Run it again after an app updates |
| `memory` | Shows free memory and which apps are using the most |
| `adblock` | Private DNS through AdGuard (free). Also `adblock mullvad`, `adblock nextdns <id>`, `adblock off` |
| `backup` | Saves the app list and settings to `backups/` (done automatically before `clean`) |
| `restore` | Brings back the apps and settings that were changed (not `boost` or cleared caches). `restore <package>` brings back just one app |

### When a streaming app lags (ARVIO, Nuvio and others)

A newly installed or just-updated app runs partly in a slow, interpreted mode until the TV optimises it while idle, which on a Fire Stick can take days. That's why an app installed today feels sluggish next to one you've had for months.

1. **`./tv-debloat.sh boost`** compiles the parts of those apps you use most, right away. Use a new app for a few minutes first, so the TV knows which parts those are. Add other apps to `lists/boost.txt`.
2. **Turn off trailers in ARVIO.** Autoplaying trailers on the Home screen are the heaviest thing it does on a Fire Stick. In **Settings → Trailers**, turn off **Trailer Auto-Play**. If you'd rather keep them, raise **Trailer Delay** and turn off **Trailer Sound**.
3. **Use Nuvio's recommended settings for your device.** Nuvio suggests playback and buffer settings based on how much memory the device has; pick those.
4. **Close what's running in the background.** `./tv-debloat.sh memory` shows what's using memory, and `boost` closes background apps when it finishes.

### Opening shows in ARVIO from the Fire TV home screen

This isn't possible on Fire TV. When you click a show on the Fire TV home screen, it opens one of Amazon's partner apps (Prime Video, Netflix and so on), and Amazon doesn't let sideloaded apps join that list. ARVIO does publish a "Continue watching" row to the home screen, but only Android TV and Google TV display it.

What you can do instead:
- **Put ARVIO first in your apps row.** Highlight it under Your Apps, press the ☰ (menu) button on the remote, and choose **Move to front**.
- **Open Stremio links in ARVIO.** ARVIO handles `stremio://` links, so when you open one (for example, to install an addon) you can choose ARVIO instead of Stremio.

### Add your own apps

TV makers add their own promo and tracking apps, and the names differ by brand. Run `scan`, look at the "Other suspicious-looking apps" section, and put the ones you want gone into `lists/custom.txt`, one per line. Essential apps (launcher, settings, keyboard, Play Store, Google services) are hard-protected and always skipped, even if you list them.

### What's in the lists

- `lists/android-tv-safe.txt`, `lists/fire-tv-safe.txt`: sponsored rows, telemetry, crash uploaders, partner promos and rarely used extras.
- `lists/android-tv-extra.txt`, `lists/fire-tv-extra.txt`: real features you might use. Each one has a note saying what stops working.

On Fire TV, removing the OTA updater (in the extra list) stops ads returning with updates, but also stops **security updates**. That trade-off is your call.

### What this can't do

- **Ads built into the home screen itself** (the big banners on Fire TV and on some Google TV launchers) come from the launcher app. Removing that would leave you with no home screen. The fix is a replacement launcher such as **Projectivy Launcher** (free, in the Play Store) set as default. Newer Fire OS versions block replacement launchers.
- **Ads inside apps** like YouTube are served from the same servers as the video, so DNS blocking can't remove them.
- **A slow TV is often just low RAM.** Turning off background apps and shortening animations helps, but a cheap TV with 1.5 GB of RAM won't become a Shield. Many people plug in a $30–50 streaming stick and leave the TV's own software unused.

---

## Other TVs

Samsung (Tizen), LG (webOS), Roku and Vizio don't allow apps to be removed, but you can still cut down ads a lot:

1. **Block ad servers with DNS.** In the TV's network settings, set DNS manually to **AdGuard DNS: `94.140.14.14` / `94.140.15.15`**. Better still, set it on your **router** to cover every device in the house, or run [Pi-hole](https://pi-hole.net) for full control.
2. **Turn off the TV's own tracking and ads in its settings:**
   - **Samsung:** Settings → Support → Terms & Privacy → turn off *Viewing Information Services*, *Interest-Based Advertisement* and *Voice Recognition*. Settings → General → turn off *Autorun Smart Hub* and *Autorun Last App*.
   - **LG:** Settings → General → System → Additional Settings → turn off *Home Promotion*, *Content Recommendation* and *Live Plus*. Under User Agreements, untick *Viewing Information* and *Interest-Based Advertising*.
   - **Roku:** Settings → Privacy → Advertising → *Limit ad tracking*. Settings → Privacy → Smart TV experience → turn off *Use info from TV inputs*.
   - **Vizio:** Settings → Admin & Privacy → turn off *Viewing Data*.
3. **Disconnect the TV from the internet** and use a streaming stick for apps. This is the most effective fix for a slow, ad-heavy smart TV.
