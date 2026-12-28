# homebrew-tap

```
brew tap porkloin/tap
brew install <formula>
```

## Formulas

| Formula | Description |
| --- | --- |
| [hdrneon](https://github.com/porkloin/hdrneon) | HDR test scene: neon tubes above reference patches, in SDR, HDR10 or scRGB |
| [clickflash](https://github.com/porkloin/clickflash) | Black window that flashes white on every click, for click-to-photon latency |
| [moonshine](https://github.com/hgaiser/moonshine) | Moonlight-compatible game streaming server (Linux x86_64) |

## moonshine

Needs systemd, glibc 2.39 or newer, and bubblewrap, pipewire, wireplumber and Xwayland from your distro.

After installing, run the root-level setup once:

```sh
sudo moonshine-setup-system
```

It installs the udev rules, kernel module list, systemd unit, `moonshine` group, polkit rules, Vulkan layer manifest and
(where AppArmor is used) AppArmor profile, then starts `moonshine@$SUDO_USER.service` and turns on lingering. Run it
again after an upgrade that changes those files, and after every upgrade on SELinux hosts. To undo it:

```sh
sudo moonshine-setup-system uninstall
```

## Updates

`.github/workflows/bump.yml` checks each formula's repo daily and lands new releases through a pull request, once they
install and pass their tests. A failed moonshine run usually means the release added or removed files compared to
`scripts/layouts/moonshine.txt`: update the formula and `scripts/moonshine-setup-system.sh` for them, then run
`scripts/bump.sh moonshine vX.Y.Z --accept-layout`.
