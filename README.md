# freebsd-gnome-power

Tools to control GNOME power management for monitors on FreeBSD.


## Versions

**The tools have no minimum version.** They operate on FreeBSD 13, on FreeBSD
14, and on FreeBSD 15. They use only base system commands and the standard
GNOME packages. The ConsoleKit2 substitution has been in the ports tree for
many years, so the tools apply to an old release in the same way.

One requirement applies to all versions. `screens-off` needs an **X11**
session, because it sends DPMS commands with `xset`. DPMS is a part of the X11
protocol. The script operates with Xorg, and it operates with XLibre. The
script does not operate on a Wayland session. Check your session type with this
command:

```sh
echo "$XDG_SESSION_TYPE"
```

`gnome-power-doctor` operates on a Wayland session, but it stops the DPMS
checks. All other checks give a result.

### The system that supplied the measurements

Each log file in `docs/evidence/` comes from this system:

| Component        | Version            |
| ---------------- | ------------------ |
| FreeBSD          | 15.1-RELEASE-p1    |
| GNOME            | gnome-shell 47.10  |
| X server         | XLibre             |
| Graphics driver  | NVIDIA 595.84      |
| Graphics card    | Quadro RTX 4000    |

Read this table as the source of the measurements. Do not read it as a
requirement. No idea if it works for anyone else... but YMMV.

The **fault** is specific to these versions. On GNOME 47.10 and FreeBSD 15.1,
the idle timers start, but `gsd-power` does not apply the related actions. Your
own versions can give a different result. This is the correct condition: the
diagnosis is your measurement, not this table.
`docs/why-this-exists.md` gives the method.

If you use FreeBSD 13 or FreeBSD 14, `gnome-power-doctor` gives you the same
report on your own system. The author did not test the tools on those releases.
A report of your result is welcome.

## Why these tools exist

On Linux, GNOME suspends the machine when it calls **systemd-logind**. FreeBSD
has no logind. Therefore the ports tree changes `gnome-settings-daemon` to use
**ConsoleKit2**.

This change is the most important fact about GNOME power management on FreeBSD.
No upstream GNOME document records the change. Each guide that you find tells
you about a logind sequence. That sequence does not exist on your machine.

Thus you have no correct document to read when the display does not blank, or
when the machine does not suspend. It is easy to make an incorrect assumption at
this point: that GNOME is a Linux program, and that the FreeBSD port is not
complete.

The port is complete. This is the correct sequence:

```
gsd-power
  └─ org.freedesktop.ConsoleKit.Manager.Suspend      (not login1!)
       └─ polkit  org.freedesktop.consolekit.system.suspend
            └─ /usr/local/lib/ConsoleKit/scripts/ck-system-suspend
                 └─ /usr/sbin/zzz
                      └─ acpiconf -s3
```

The sequence has six steps. Each step can fail. A step that fails does not
always give an error message.

**[docs/why-this-exists.md](docs/why-this-exists.md)** gives more data. That
document records a full diagnosis. It also records the two measurement errors
that give incorrect results. The raw measurements are in `docs/evidence/`.

## Tools

### `gnome-power-doctor`

This tool examines each step in the sequence. Then it tells you which step is
defective. The tool only reads data. It does not suspend the machine. It does
not blank the display.

```
$ gnome-power-doctor

Suspend backend
  OK    gsd-power uses ConsoleKit (this is correct on FreeBSD)
        org.freedesktop.login1 is absent. This is correct on FreeBSD, ConsoleKit replaces it.
  OK    ConsoleKit reports CanSuspend=yes

Session registration
  OK    The session is active
  OK    The session is local
  OK    polkit permits suspend for this session
...
  16 passed, 0 warnings, 0 failures
```

The tool checks these items:

- the daemons that must be in operation
- the backend that the build of `gsd-power` uses
- the `CanSuspend` property of ConsoleKit
- the registration of the session, and the activity of the session
- the polkit permission to suspend
- the suspend helper scripts
- the ACPI sleep states
- the GNOME idle settings
- the idle inhibitors that applications hold
- the DPMS state

### `screens-off`

This tool uses DPMS to set your monitors to a low-power state. The tool operates
when you give the command.

```
screens-off          # blank the displays 1 second after the command
screens-off -d 5     # blank the displays 5 seconds after the command
screens-off -n       # blank the displays immediately
screens-off -s       # show the DPMS state, blank no display
```

Do not use the power button of the monitor for this task. The power button
disconnects the DisplayPort link or the HDMI link. The graphics driver then
detects a disconnected monitor. GNOME moves each window to the monitors that
stay connected. Your windows are then in different positions when you come back.

DPMS is different. DPMS keeps the link and the display mode. Only the panel goes
to a low-power state. The positions of your windows do not change.

The `screens-off` script does two things that the `xset dpms force off` command
does not do:

- **The script waits before it blanks the displays.** If you start the script
  with a keyboard shortcut, the keystroke stays in the X input queue for a short
  time. The keystroke can arrive after the displays go off. The keystroke then
  makes the displays come on again. A delay prevents this condition. Use the
  `-d 3` option if your keyboard shortcut appears to do nothing.
- **The script checks the result.** The `xset` command reports that the request
  is successful. The `xset` command does not report the state of the display.
  The script reads the DPMS state until the X server reports `Off`, `Standby`,
  or `Suspend`. The script gives an error message if a display does not stay off.
The message does not assume the cause. An input event is one cause.
A driver that ignores DPMS is another cause.

### `screens-idle`

This tool sets the monitors to a low-power state after a period with no input.
The default period is 30 minutes.

```
screens-idle            # blank after 30 minutes with no input
screens-idle -m 5       # blank after 5 minutes with no input
screens-idle -s         # show the idle time and the monitor state, then exit
```

`screens-off` acts when you give the command. `screens-idle` acts when the idle
time reaches the limit. Both tools send the same DPMS request.

GNOME sets the three X DPMS timers to 0 at start. The X server then does not
blank the monitors. `gsd-power` blanks only after the screensaver is active.
On the machine that supplied the measurements, the idle time passed that limit
and the monitors stayed on. `screens-idle` does not use that path. It reads the
Mutter idle time. Then it runs `screens-off`.

An application can hold an idle inhibitor. Flag 8 is that inhibitor. A browser
takes it when the browser plays media. `screens-idle` leaves the monitors on
while that inhibitor stays in place.

Start `screens-idle` inside the desktop session. The script stays in operation.
Move the mouse or press a key to set the monitors on again. The X server does
that. The script does not send an "on" request.

## Installation

```sh
sh install.sh                       # install the tools in ~/.local/bin
sh install.sh /usr/local/bin        # or install them in a different directory
sh install.sh --autostart           # also start screens-idle at graphical login
```

The default installation writes only to your home directory. It changes no
system service. `--autostart` writes one file in `~/.config/autostart`.
Use `doas` if you give a directory that your user account cannot write to.

### Optional: assign a keyboard shortcut

```sh
P=/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom0/
S="org.gnome.settings-daemon.plugins.media-keys.custom-keybinding:$P"
gsettings set org.gnome.settings-daemon.plugins.media-keys custom-keybindings "['$P']"
gsettings set "$S" name 'Blank displays (DPMS off)'
gsettings set "$S" command "$HOME/.local/bin/screens-off -d 1"
gsettings set "$S" binding '<Super><Alt>b'
```


## Notes from the diagnosis

**`org.freedesktop.login1` is not present. This condition is correct.** You find
nothing when you look for this service. This result appears to show the cause of
the fault. This result does not show the cause of the fault. ConsoleKit supplies
the `org.freedesktop.ConsoleKit` service and no other service. Do not make an
assumption about the necessary bus name. Use this command to find the backend
that the build of `gsd-power` uses:

```sh
strings /usr/local/libexec/gsd-power | grep ConsoleKit
```

`gsd-power` is not on `PATH`. It is in `/usr/local/libexec`.

**Automatic suspend is usually not the correct goal on a workstation.** The
firmware supplies the S3 state if `hw.acpi.supported_sleep_state` contains S3.
This does not show that the resume operation is correct. The resume operation is
the less reliable half of the sequence. The resume operation is even less
reliable with NVIDIA graphics hardware. Set `sleep-inactive-ac-type` to
`'nothing'`, then blank the display instead. Display blanking gives you the
decrease in power consumption and the protection against screen burn-in. It does
not put your session at risk on a resume path that you cannot easily test.

```sh
gsettings set org.gnome.settings-daemon.plugins.power sleep-inactive-ac-type 'nothing'
```

**An idle inhibitor stops display blanking and gives no message.** Any
application can take an idle inhibitor. Flag bit 8 (`INHIBIT_IDLE`) means "do not
set this session to the idle state". This flag stops display blanking, display
dimming, and the screensaver together. A browser takes an inhibitor when it plays
media, and this behaviour is correct. But an inhibitor that the application does
not release is a defect. A defect of this type looks the same as defective power
management. `gnome-power-doctor` shows each inhibitor with its owner, its reason,
and its flags.

**In `xset q`, the values `Standby: 0  Suspend: 0  Off: 0` come from
`gsd-power`.** At start, `gsd-power` sets the three X DPMS timers to 0. The X
server then does not blank the monitors. The zero values are not a value that
you set by mistake. A later `xset dpms 1800 1800 1800` can set the timers
again. That X timer does not look at a GNOME idle inhibitor. `screens-idle`
does. `gsd-power` blanks only after the screensaver is active. If that action
does not change the DPMS state, use `screens-idle`.

**Measure the idle behaviour. Do not calculate it from other data.** Each input
resets the session idle timer. This includes the keystrokes that you make in the
terminal that you do the test from. Read the counter directly with this command.
Then do not touch the machine:

```sh
dbus-send --session --print-reply --dest=org.gnome.Mutter.IdleMonitor \
  /org/gnome/Mutter/IdleMonitor/Core \
  org.gnome.Mutter.IdleMonitor.GetIdletime
```

**Check your test tools before you accept a negative result.** On the machine
that supplied this data, `logger` did not write to `/var/log/messages`. This
fault made a serviceable suspend backend look completely inoperative. An absence
of log entries is evidence only after you show that the log function operates
correctly.

## Licence

BSD 2-Clause. See `LICENSE`.
