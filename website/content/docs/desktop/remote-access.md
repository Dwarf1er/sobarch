+++
title = "Remote Access"
description = "Streaming a desktop or games from a sobarch machine to another one with Moonshine and Moonlight, at home or over your own WireGuard tunnel."
weight = 38
template = "docs/page.html"

[extra]
lead = "Moonshine runs a desktop or a game in a session of its own and streams it, Moonlight views and controls it, and a WireGuard tunnel you host yourself carries it across the internet. No third-party service is involved."
toc = true
+++

Install the **Remote Access** [software profile](../../installer/software-profiles/)
from the installer or from **Sobarch, Install Apps**. It adds:

- `moonshine-bin`: the streaming host, on the machine you want to reach.
- `sobarch-aq-clamp`: lets Hyprland run inside Moonshine (see
  [below](#the-hyprland-desktop-app)), on the same machine.
- `moonlight-qt`: the client, on the machine you connect from.
- `wireguard-tools`: for the VPN menu, used when you connect from
  outside your home network.

Install it on both machines; it's harmless on the one that doesn't need
a given part.

Moonshine starts as soon as it's installed and at every boot, before
anyone logs in, so the machine stays reachable after a reboot or a power
cut. Stopping it from the menu lasts until the next boot. To turn it off
for good, run `sudo systemctl disable --now moonshine@$USER`. On a
machine with more than one user account it isn't started automatically,
since two Moonshines would want the same ports; start it for one account
with `sudo systemctl enable --now moonshine@NAME` and `sudo loginctl
enable-linger NAME`.

The host needs a GPU with Vulkan video encoding (AMD RDNA2 or newer,
NVIDIA RTX, or Intel Arc), and clients need Moonlight 6.0 or newer.

## How it works

Moonshine doesn't capture your screen. Each stream runs in a compositor
of its own, at the client's resolution, and Moonlight shows the app you
picked:

- **Hyprland Desktop**: a second Hyprland session with your config,
  keybindings, files and apps. It doesn't show the windows already open
  on the host.
- **Steam** (Big Picture), and each of your Steam games.

The host stays usable while someone streams, and nobody sitting at it
sees the stream.

Why not a tool like RustDesk? Remote control on Wayland goes through the
desktop portal's `RemoteDesktop` interface, and Hyprland's portal doesn't
provide it, so those tools can view a Hyprland session but can't control
it. Moonshine sidesteps this: it runs the session itself, so it owns the
screen and the input.

### The Hyprland Desktop app

Hyprland doesn't run inside Moonshine's compositor as shipped. Its
Wayland backend (aquamarine) always asks for version 6 of two core
Wayland interfaces, whatever the compositor it runs inside offers.
Moonshine's offers less, so Hyprland exits at startup. This is
[hyprwm/aquamarine#398](https://github.com/hyprwm/aquamarine/issues/398),
closed upstream as not planned.

`sobarch-aq-clamp` works around it: a small library, loaded into that one
Hyprland only, that lowers those requests to the versions Moonshine
offers. Apps you open inside the session don't load it.

The session uses `~/.config/hypr/remote.lua`, which loads your normal
`hyprland.lua` but skips what only makes sense on the host (idle lock,
automounting, lid handling, theme regeneration), starts the bar,
notifications and wallpaper, and draws every frame: the stream turns
black when a nested Hyprland stops sending new ones. Compared with your
desktop:

- It never locks or blanks the screen on idle.
- Apps that allow only one copy, such as Steam or a browser profile,
  may refuse to open while they're running on the host.
- Password prompts from polkit don't appear: the stream has no login
  session for them to attach to.

## At home, on the same network

### On the host

Moonshine is already running. **Super, System, Remote Access** shows its
state and starts or stops it without asking for a password: sobarch
allows you to manage your own Moonshine. Before each start, sobarch makes
sure `~/.config/moonshine/config.toml` contains the Hyprland Desktop app.

**Open Control Panel** (`https://localhost:47990`) shows paired devices,
apps and logs. Accept the browser's certificate warning; Moonshine uses a
self-signed one.

Sobarch opens Moonshine's streaming ports in the firewall while
`moonshine-bin` is installed. The control panel's port stays closed, so
that page is reachable only from the host itself.

### On the client

1. Open Moonlight. The host should appear by its name: every sobarch
   install runs Avahi, so mDNS discovery works on the local network. If
   it doesn't, choose **Add Host** and enter the host's IP address.
2. Click the host. Moonlight shows a 4-digit PIN.
3. On the host, open the control panel's **Clients** page, enter the PIN
   and give the device a name. Moonlight shows the host as paired.
4. Pick **Hyprland Desktop** to start streaming.

You only pair once per client.

### Keyboard shortcuts

Both machines run the same keybindings, so decide where `Super` should
go. In Moonlight's settings, **Capture system keyboard shortcuts** set to
*Only in fullscreen* keeps your local shortcuts while the stream is in a
window and sends everything to the host in fullscreen; *Always* sends
them in a window too.

You can always get control back with Moonlight's own shortcuts, which it
keeps even while capturing everything:

| Shortcut | Action |
| --- | --- |
| `Ctrl+Alt+Shift+Z` | Release the keyboard and mouse back to your machine |
| `Ctrl+Alt+Shift+X` | Toggle fullscreen |
| `Ctrl+Alt+Shift+Q` | End the stream |

They're also listed in the keybindings cheat sheet (`Super+/`) when
Moonlight is installed. On a Mac keyboard, `Alt` is `Option`.

## From outside your home

Moonlight needs a network path to the host. Instead of exposing Moonshine
to the internet, sobarch sets up a private WireGuard tunnel between your
machines. The host's side of it runs on the same machine as Moonshine, and
it works with your own router; only one setting on it has to change.

You need:

- A public address for your home connection that isn't shared with other
  customers. Check this first: log in to your router (or the ISP's modem
  if that's a separate device), note its WAN or Internet IP address, and
  compare it with what `curl ifconfig.me` prints on the host. If they
  differ, your provider uses carrier-grade NAT, and no port forward can
  reach you.
- Access to the router's port-forwarding page.

### 1. Set up the server

On the host, open **Super, System, VPN** and choose **Set Up Server**.
Enter your home's public IP address or a hostname that points to it.
Sobarch can't look this up for you without asking an outside website, so
you enter it. If your address changes, use **Public Address** later; that
setting only applies to devices you add afterwards.

This creates a WireGuard interface (`wg0`, address `10.8.0.1`) and opens
UDP port `51820` in the firewall. The port opens only now, and closes
again if you remove the server.

### 2. Forward the port on your router

Create a port forward with these values. Field names vary by router:

| Setting | Value |
| --- | --- |
| Protocol | UDP only |
| WAN (external) port range | `51820` to `51820` |
| LAN (internal) port range | `51820` to `51820` |
| Destination / LAN IP | the host's address on your network |

Also give the host a fixed address with a DHCP reservation, so the
forward doesn't break when its address changes. Mesh nodes and extenders
usually don't have this page; use the gateway or modem they connect to.

### 3. Add a device

Still in the VPN menu on the host, choose **Add Device** and name it (for
example `laptop`). Each device gets its own keys and its own address
(`10.8.0.2`, `10.8.0.3`, ...), and only traffic for the host goes
through the tunnel.

- **A phone or other device with the WireGuard app:** scan the QR code.
- **Another sobarch machine:** the config is saved as
  `~/.config/sobarch/wireguard/NAME.conf`. Copy it across (for example
  with LocalSend), or copy its contents to the clipboard.

The config contains that device's private key. Delete the file once it's
imported, and treat it like a password.

### 4. Connect from the client

On the other sobarch machine, open **System, VPN, Import Config** and pick
the file (the list shows `.conf` files in your home folder, Downloads and
`~/.config/sobarch/wireguard`) or choose **Paste from Clipboard**. The
tunnel appears under **Tunnels**; press `Enter` on it to turn it on or
off. It doesn't start by itself at boot.

### 5. Test it

Test from a different network, such as a phone's hotspot. From inside your
own network the public address often doesn't work even when everything is
correct, because many routers can't loop traffic back to their own public
address.

1. With the tunnel on, run `ping -c3 10.8.0.1` on the client. Replies mean
   the tunnel works.
2. On the host, `sudo wg show` lists each device with its latest
   handshake. A recent one means packets are arriving.
3. In Moonlight, choose **Add Host** and enter `10.8.0.1`. mDNS discovery
   doesn't cross the tunnel, so you add it by hand once. Pair with the PIN
   as before if this client hasn't paired yet, then stream.

Turn the server on or off, remove a device, or remove the server from the
same menu. Removing a device cuts its access immediately.

### Staying reachable after a power cut

Moonshine and the VPN server both start at boot, without anyone logging
in. A few things outside sobarch decide whether the machine comes back:

- **Power:** in the firmware (BIOS/UEFI) settings, set the option usually
  called *Restore on AC Power Loss* to *Power On* or *Last State*.
  Otherwise the machine stays off when power returns.
- **The boot menu:** it must boot on its own. `sudo grep -i timeout
  /boot/limine.conf` should not print `timeout: no`.
- **Its address on your network:** the DHCP reservation from step 2, so the
  port forward still points at it after the router restarts.
- **Your public address:** a power cut restarts the modem too, and many
  providers hand out a new address then. Devices would keep calling the
  old one. Use a dynamic DNS hostname (most routers have a DDNS setting)
  as the server's **Public Address**, then add your devices; the setting
  only applies to devices added after it changes.

Test it before relying on it: restart the machine, leave it at the login
screen, and stream Hyprland Desktop from a phone hotspot.

### If it doesn't work

- **No handshake on the host, and the ping fails:** packets aren't getting
  in. Check that the forward is saved, uses UDP, and points to the host's
  current address; that you're not behind carrier-grade NAT; and that the
  device's config uses your public address (not the LAN one).
- **Handshake appears but the ping fails:** the firewall. On the host,
  `sudo nft list chain inet filter input | grep sobarch` should list
  rules for WireGuard (UDP `51820`) and, if Moonshine is installed, for
  Moonshine. If it prints nothing, see the next section.
- **Ping works but Moonlight can't connect or pair:** make sure Moonshine
  is running (the Remote Access menu shows its state) and that you entered
  `10.8.0.1`.
- **Moonlight can't find the host on the home network:** Avahi has to be
  running on both machines (`systemctl is-active avahi-daemon`). Otherwise
  add the host by its IP address.
- **"Application failed to start" (error 503):** the log says why:
  `journalctl -u moonshine@$USER`, or the control panel's **Logs** page.
  For Hyprland Desktop, check that `sobarch-aq-clamp` is installed; without
  it the log shows `invalid version for global xdg_wm_base`.
- **Hyprland Desktop is black, or parts only show while the mouse moves:**
  `~/.config/hypr/remote.lua` must turn off `debug.vfr` and start the
  wallpaper; compare it with the copy in sobarch-skel
  (`/usr/share/sobarch/skel/.config/hypr/remote.lua`).

## Moving from Sunshine

Sobarch used Sunshine before Moonshine. Sunshine streamed one of your real
monitors instead of a session of its own. On a machine that has it:

1. Run **Update System**.
2. Remove it: `sudo pacman -Rns sunshine-bin`. Its settings in
   `~/.config/sunshine` can be deleted.
3. Install `moonshine-bin` and `sobarch-aq-clamp` from **Install Apps**.
   Installing Moonshine starts it at boot and removes Sunshine's leftover
   firewall rule.
4. Pair each client again: Moonlight sees Moonshine as a new host.

## Systems installed before Remote Access

New installs get everything above automatically. A machine installed
earlier receives the new menus and scripts through **Update System**, but
not the system changes underneath them, because those are applied once at
install time. Without them the firewall rules disappear at the next
reboot. On each such machine:

1. Install the packages: `sudo pacman -S --needed avahi nss-mdns
   wireguard-tools`, then **Install Apps** for the Remote Access profile
   (or `moonlight-qt`, `moonshine-bin` and `sobarch-aq-clamp` individually).
2. Turn on mDNS: `sudo systemctl enable --now avahi-daemon`, then let
   hostnames resolve through it:

   ```sh
   sudo sed -i '/^hosts:/ s/\(mymachines \)\?resolve /mdns_minimal [NOTFOUND=return] &/' /etc/nsswitch.conf
   ```

3. Teach the firewall about exception files. In `/etc/nftables.conf`, remove
   any streaming rules you added by hand, then add these lines to the
   `input` chain after the LocalSend rules, and load the file:

   ```
   # mDNS
   udp dport 5353 accept

   # Exceptions added by firewall-open.sh (Moonshine, WireGuard)
   include "/etc/nftables.d/*.nft"
   ```

   ```sh
   sudo mkdir -p /etc/nftables.d
   sudo nft -c -f /etc/nftables.conf && sudo nft -f /etc/nftables.conf
   ```

   Then on a Moonshine host, `sudo /usr/local/lib/sobarch/firewall-open.sh sync
   moonshine moonshine-bin` writes its rule file. The WireGuard one is
   written when you set up the server.

See [Security](../../reference/security/) for everything the firewall opens
and why.
