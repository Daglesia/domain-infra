# Wi-Fi watchdog

Runs on the Raspberry Pi (`raspberka-ekran`). It pings the router every minute and recovers the connection when the router stops answering:
- After 3 failed checks in a row, and then every 5, it logs the Wi-Fi state and reconnects.
- After 15 failed checks in a row it reboots the Pi, but only if the Pi has been running for at least 2 hours.

The reason for it is described in IDR `26-12-16-raspberry-unreachable`.

ArgoCD does not deploy these files. After changing them here, install them on the Pi again.

The playbook in `ansible` installs them automatically. The steps below do the same by hand.

## Install

1. Find the name of the Wi-Fi connection on the Pi:

```
nmcli -f NAME,TYPE connection show --active
```

2. Copy this folder to the Pi and run the commands below inside it. Replace `<name>` with the name from step 1. The real name should not be committed.

```
CON="<name>"
sed "s|WIFI_CONNECTION_NAME|$CON|" wifi-watchdog | sudo tee /usr/local/sbin/wifi-watchdog >/dev/null
sudo chmod 755 /usr/local/sbin/wifi-watchdog
sudo cp wifi-watchdog.service wifi-watchdog.timer /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now wifi-watchdog.timer
```

If the router address is not `192.168.18.1`, change `GW` in the script first.

3. Turn off Wi-Fi power saving, which can cause dropouts. The second command keeps it off after a reboot:

```
sudo iw dev wlan0 set power_save off
sudo nmcli connection modify "$CON" 802-11-wireless.powersave 2
```

Persistent journald logging should also be enabled, otherwise the watchdog's log is lost when it reboots the Pi.

## Check

The router has to answer pings, otherwise the watchdog will reboot a healthy Pi:

```
ping -c 3 -I wlan0 192.168.18.1
systemctl list-timers wifi-watchdog.timer
sudo journalctl -u wifi-watchdog --since "15 min ago"
```

The log should not contain `unreachable`.

## Test the reconnect

Only run this near the Pi, because it reconnects the Wi-Fi. It uses an address that never answers:

```
for i in 1 2 3; do sudo GW=192.0.2.1 /usr/local/sbin/wifi-watchdog; done
```

It should count failures 1 to 3 and end with `Connection successfully activated`. If the count restarts, the timer ran in between, so run it again.

## Turn off

```
sudo systemctl disable --now wifi-watchdog.timer
```
