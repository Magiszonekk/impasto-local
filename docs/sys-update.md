# sys-update

Monthly system update from a pinned Arch Linux Archive snapshot. The repositories are pinned by date in
`/etc/pacman.d/mirrorlist`; between updates `pacman -Syu` changes nothing. `sys-update` moves the date and does
the full update with a rollback point, a boot-chain check and the impasto overlay.

Installed to `~/.local/bin` by `apply.sh` (`bin/sys-update`, `bin/sys-update-review`). The reviewing agent is the
Hermes profile `update-checker`, created by `finish.sh` with the rules from `hermes/update-checker.SOUL.md`.

## Usage

    sys-update [flags] [YYYY/MM/DD]

Flags go before the date. Without a date the 1st of the current month is used, so pass the date explicitly
when that is not later than the current pin (the script refuses an equal or earlier date).
Open the sudo window first: the agent reads `/boot` through `sudo -n`.

| Flag | Meaning |
|---|---|
| (none) | The agent reviews the update. A clean `GO` starts it without a question; anything else shows the text and asks `[y/N]`. |
| `--ask` | Always show the agent's review and ask `[y/N]`, even after `GO`. |
| `--no-agent` | Skip the agent: deterministic preflight, then `[y/N]`. |
| `--check` | Read-only: space, archive date, new commits, do the patches still apply. No agent, changes nothing. |
| `-h`, `--help` | Print the header of the script. |

`--ask` with `--no-agent` is an error, as is an unknown flag.

Examples:

    sys-update --check 2026/12/03
    sys-update 2026/12/03
    sys-update --ask 2026/12/03

## What it does

1. Preflight: `flock` (one update at a time), at least 10 GB free on `/` and 150 MB on `/boot`, the date exists
   in the archive, `update.sh --check` (would the Quickshell patches apply to the author's new version).
2. Agent review (`sys-update-review --date <date> --verdict`, about a minute, read-only). Only a clean `GO`
   skips the question. Reservations, `NO-GO`, "cannot judge", a crashed or timed-out agent and an answer
   without the `VERDICT:` line all stop and ask. Without a terminal the answer is "no".
3. `paccache -rk2`, then a snapper snapshot that must show up in `/boot/limine.conf` (waits up to 30 s).
4. Mirrorlist date, `archlinux-keyring`, `pacman -Su` inside `systemd-run --scope`, then `yay -Sua`.
   Each failure offers retry / restore the old date / abort.
5. Boot verification: initcpio log, kernel and initramfs hashes in `limine.conf`, files named by `boot():`,
   Limine binaries on the ESP. Do not reboot until it passes.
6. `update.sh --after-system-update`: pull the author and the overlay, re-apply the patches, rebuild the hyprpm
   plugins when Hyprland changed, restart Quickshell.
7. Summary: kernel and Hyprland versions, snapshot number for rollback, `.pacnew` files, reboot hint.

Rollback: pick the snapshot "sys-update: przed ..." in the Limine menu, check it, then make it permanent
(`snapper rollback` or the limine-snapper-sync procedure). `/boot` is outside btrfs, so a snapshot does not
bring back an older kernel; `linux-lts` is the fallback for that.

## sys-update-review (alias `sur`)

Builds a report in `~/.local/state/sys-update/` (packages, Arch news, Hyprland release notes, boot chain, AUR,
`update.sh --check`, the author's new commits, `hypr-custom/*.lua`) and hands it to the agent.

    sur [days] [--date YYYY/MM/DD] [--no-agent] [--print] [--verdict]

`--verdict` is what `sys-update` uses: no TTY, the answer on stdout, the verdict in the exit code
(0 GO, 10 reservations, 11 NO-GO, 12 cannot judge, 13 agent failed). The agent is a filter, not a guarantee;
the hard checks above do not depend on it.

## Not tested

A real update that changes the kernel or Hyprland, the initcpio check on a rebuilt initramfs, booting from a
snapshot, and the new machine path (`bootstrap.sh` + `finish.sh`).
