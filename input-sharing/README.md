# Keyboard and mouse sharing: PC → tablet

The PC (Linux Mint, X11) runs a **Barrier** server. The tablet (Fedora KDE,
Wayland) runs a **Deskflow** client. Deskflow understands Barrier's protocol, so
the two work together. Mint 22 has no Deskflow package for Ubuntu 24.04, but its
own repo ships Barrier.

`mwb-linux` (Mouse Without Borders) only talks to Windows PowerToys, so it is no
use between two Linux machines.

## Scripted setup

1. **PC**: install and start the server. The tablet goes on the right or left of the PC.
   ```
   ./barrier-server-setup.sh install right
   ```
   It prints the server's SHA256 fingerprint.

2. **Tablet**: install and start the client with the PC's IP and that fingerprint.
   ```
   ./deskflow-client-setup.sh install 192.168.1.10 <server-sha256>
   ```
   It prints a `trust-client` command.

3. **PC**: run the printed command so the server accepts the tablet.
   ```
   ./barrier-server-setup.sh trust-client <client-sha256>
   ```

4. Move the mouse off the chosen PC edge. The first time, Plasma on the tablet
   asks to allow remote input control: choose **Allow**, and **Remember** if offered.

Both sides run as systemd **user** services that start with the desktop session:
`systemctl --user status barriers` on the PC, `systemctl --user status deskflow-client`
on the tablet. The tablet connects out to the PC on TCP 24800, so only the PC's
firewall matters (`sudo ufw allow 24800/tcp` if ufw is on).

## GUI setup (alternative)

1. PC: `sudo apt install barrier`, open **Barrier** → **Server** → **Configure Server…**,
   drag a new screen next to the PC, name it `uke` (the tablet's hostname), OK, **Start**.
2. Tablet: open **Deskflow** → client mode ("use another computer's keyboard and
   mouse"), server IP of the PC, **Start**.
3. Accept the certificate fingerprint on both sides the first time.
