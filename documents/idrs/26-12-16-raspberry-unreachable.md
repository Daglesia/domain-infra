# Raspberry Pi unreachable

## Status

Accepted.

## Context

On the 16th of December at about 22:05 CET the Raspberry Pi (`raspberka-ekran`) became unreachable. It stayed that way for about 7 hours, until it was rebooted on the 17th at about 05:22 CET. It is the only control-plane node, so the Kubernetes API was unreachable with it. The Pi did not crash: its containers kept logging during the outage, but without a network connection. No system logs from before the reboot exist, because the persistent journald logging proposed in IDR `26-07-09-raspberry-shutdown` was never put in place. The exact cause is therefore not proven.

What was considered:
- **ArgoCD upgrade:** the first suspect, because the upgrade was being prepared that evening. It was only applied on the 17th at about 13:20 CET, so it is not the direct cause. ArgoCD was syncing `victoria-metrics` right before the connection dropped, so that load may have been a trigger, but this is not proven.
- **Temperature:** ruled out, unlike in July. Metrics from before the outage show 66-70°C, which is below the throttling point of about 80°C.
- **Wi-Fi:** the most likely cause. The Pi is connected only through Wi-Fi, and Wi-Fi power saving, a known cause of dropouts, was turned on. The connection seems to have dropped and never come back: from 22:54 until the reboot, containers on the Pi logged `network is unreachable`. `dag-mini-pc` showed no sign of a wider network failure, but a fault in the router's Wi-Fi is not ruled out.

The investigation also found that the Pi was overloaded, which made the Kubernetes API stall:
- 404 MB of 3.7 GB memory was available, and 604 MB was swapped out.
- The k3s database is on the SD card, and k3s logged 1278 slow queries on the 17th by about 14:10 CET.
- The CloudNativePG and VictoriaMetrics operators had each restarted more than 180 times in under 6 days, because they exit when the API does not answer in time.
- The ArgoCD upgrade on the 17th timed out, and k3s uninstalled and reinstalled ArgoCD.
- Apps without node placement rules had been scheduled on the Pi again, despite the July decision to keep it light.

## Decision

A cable cannot be run to the Raspberry Pi, so it stays on Wi-Fi. Wi-Fi power saving was turned off.

A watchdog was created on the Raspberry Pi, so a lost Wi-Fi connection no longer needs someone to reset the Pi by hand. It pings the router every minute:
- After 3 failed checks in a row, and then every 5, it logs the Wi-Fi state and reconnects.
- After 15 failed checks in a row it reboots the Pi, but only if the Pi has been running for at least 2 hours. This prevents a tight reboot loop when the router itself is down.

The watchdog is not managed by ArgoCD. It consists of `/usr/local/sbin/wifi-watchdog`, and `wifi-watchdog.service` and `wifi-watchdog.timer` in `/etc/systemd/system`. Its log can be read with `journalctl -u wifi-watchdog`. A copy of the files and the install steps are in `documents/runbooks/wifi-watchdog`, and the playbook in `ansible` installs them together with the Wi-Fi and log settings.

The Pi should only run Kubernetes itself and small supporting services. It was tainted, so new app pods are scheduled on `dag-mini-pc`:

```
kubectl taint nodes raspberka-ekran node-role.kubernetes.io/control-plane=:NoSchedule
```

The taint is not managed by ArgoCD, so it has to be applied again if the node is ever rebuilt. `NoExecute` should not be used, as it would also evict CoreDNS.

The Penpot exporter, Wiki.js, the Authentik server, the ArgoCD application controller and the CloudNativePG and VictoriaMetrics operators were moved to `dag-mini-pc`. Smaller pods already on the Pi stay there until they are recreated.

Persistent journald logging was enabled on the Pi, limited to 200 MB, so the next incident can be diagnosed.

Still to do:
- Test the watchdog's reconnect and reboot while someone is near the Pi.
- Keep a backup of `/var/lib/rancher/k3s/server` outside of the Pi. It contains cluster keys, so it must never be committed.
- Move the Pi from the SD card to a USB SSD.

## Consequences

Positive:
- The Pi should recover from a lost connection on its own, in roughly 20 minutes instead of hours
- Slow database queries dropped from about 140 to about 10 per hour, measured over the first 30 minutes
- The next incident will leave logs behind

Negative:
- More load on `dag-mini-pc`, and most apps now depend on it alone
- If the router itself is down, the watchdog still reboots the Pi about every 2 hours without fixing anything
- Each watchdog reboot makes the Kubernetes API briefly unavailable, and an unclean one risks damaging data on the SD card
- The Raspberry Pi is still the only control-plane node, and its database is still on the SD card
