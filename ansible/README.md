# Ansible

Sets up the machines underneath the cluster. Everything inside the cluster is managed by ArgoCD.

`raspberry.yaml` configures the Raspberry Pi:
- system logs that survive a reboot, limited to 200 MB
- Wi-Fi power saving turned off
- the Wi-Fi watchdog, installed from `documents/runbooks/wifi-watchdog`

It can be run repeatedly, and only changes what differs. It does not install k3s or ArgoCD.

## Requirements

- Ansible on Linux. It does not run on Windows directly, so use `dag-mini-pc` or WSL.
- A copy of this repository on that machine.
- SSH access with a key from that machine to the Pi, with a user that can use `sudo`.
- The Pi already connected to Wi-Fi. The network name is read from the Pi, so it is not stored here.

## Run

From this folder, show what would change without changing anything:

```
ansible-playbook -i inventory.yaml raspberry.yaml -u <user> --check --diff
```

Then apply it:

```
ansible-playbook -i inventory.yaml raspberry.yaml -u <user>
```

Add `-K` if `sudo` asks for a password on the Pi.

`--diff` can print the Wi-Fi network name, so check the output before sharing it.
