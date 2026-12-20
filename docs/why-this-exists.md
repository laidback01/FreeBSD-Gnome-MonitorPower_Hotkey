# Why these tools are useful on a FreeBSD desktop

This document records a diagnosis of a real fault. It also records the
conditions that made the diagnosis difficult. Each log extract that this
document quotes is in `docs/evidence/`.

This document uses Simplified Technical English (ASD-STE100).

The measurements come from FreeBSD 15.1-RELEASE-p1, with gnome-shell 47.10,
XLibre, and the NVIDIA 595.84 driver. The **method** in this document applies to
FreeBSD 13 and FreeBSD 14 in the same way. The **result** can be different on a
different version, and the method is the part that gives you your own answer.

## The condition that you find

You use GNOME on FreeBSD. One day you see this notification:

> Suspending soon because of inactivity.

Then nothing happens. Or your monitors never blank when you leave your desk. You
look for an explanation, and you make a reasonable assumption:

> *Developers write GNOME on Linux, then they port it to FreeBSD. Power
> management of this type is probably not operative here.*

This conclusion is incorrect, and it is expensive. It causes you to disable
functions that operate correctly. It causes you to install packages again that
had no defect. In the session that produced these tools, it also caused a serious
plan to **buy a different graphics card**. No graphics card can correct this
fault.

These tools replace that assumption with a measurement.

## Why the incorrect assumption is difficult to prevent

**Each troubleshooting guide that you find tells you about a different machine.**

On Linux, GNOME suspends the machine when it calls **systemd-logind**. FreeBSD
has no logind. Therefore the ports tree changes `gnome-settings-daemon` to use
**ConsoleKit2**. No upstream GNOME document records this change.

Thus you do a search. You find instructions about `loginctl` and
`org.freedesktop.login1`. You do the check, and you get this result:

```
$ dbus-send --system --print-reply --dest=org.freedesktop.login1 \
    /org/freedesktop/login1 org.freedesktop.login1.Manager.CanSuspend
Error org.freedesktop.DBus.Error.ServiceUnknown:
  The name org.freedesktop.login1 was not provided by any .service files
```

This result appears to show the cause of the fault. It does not show the cause
of the fault. This result is **correct and expected** on FreeBSD. The necessary
service is `org.freedesktop.ConsoleKit`. That service operated correctly for the
full period of the fault:

```
$ dbus-send --system --print-reply --dest=org.freedesktop.ConsoleKit \
    /org/freedesktop/ConsoleKit/Manager \
    org.freedesktop.ConsoleKit.Manager.CanSuspend
   string "yes"
```

You can easily use one hour on this incorrect result. `gnome-power-doctor` checks
the backend that the build of `gsd-power` uses. Then it reports the backend in
one line. The report includes a note that an absent `login1` is correct here.

## Why the failures are difficult to find

The sequence has six steps. **No step gives an error message when it fails:**

```
gsd-power
  └─ org.freedesktop.ConsoleKit.Manager.Suspend
       └─ polkit  org.freedesktop.consolekit.system.suspend
            └─ ck-system-suspend
                 └─ /usr/sbin/zzz
                      └─ acpiconf -s3
```

Nothing writes a useful error message. A D-Bus call returns a success code even
when the call does nothing:

```
method return time=1785514366.650624 sender=:1.1 -> destination=:1.97
```

This is the reply to a suspend request. The reply shows that the system accepted
the *request*. The reply does not show that the machine suspended. At the same
time, a defective step three levels lower gives no message in any log.

`gnome-power-doctor` examines all six steps. Then it gives the name of the
defective step.

## Two measurement errors that give incorrect results

These two errors used much time in the initial diagnosis. The output of the
doctor tool contains both errors, or its notes contain them. Thus you do not
make the same errors again.

**1. An absence of log entries is not evidence.** On the machine that supplied
this data, `logger` did not write to `/var/log/messages`. Three days of operation
with no suspend entry looked like proof that the system never tried to suspend.
It proved nothing. The log function itself was defective. A serviceable backend
looked completely inoperative.

*Check the instrument before you accept a negative result.* The doctor tool tests
each capability directly. It does not calculate a result from absent log lines.

**2. Your own keystrokes destroy an idle measurement.** Each input resets the
session idle timer. This includes the keystrokes that you make in the terminal
that you do the test from. An early test here reached only 58 seconds of idle
time against a threshold of 300 seconds, because the operator continued to type:

```
10:24:04 idle_ms=58036 monitor=On     <- highest reached
10:24:14 idle_ms=28    monitor=On     <- reset by input
```

To correct this error, read the counter directly. Then leave the machine alone:

```sh
dbus-send --session --print-reply --dest=org.gnome.Mutter.IdleMonitor \
  /org/gnome/Mutter/IdleMonitor/Core \
  org.gnome.Mutter.IdleMonitor.GetIdletime
```

## A correct answer

A measurement with no operator input gave a result that no person can dispute
(`docs/evidence/idle-blank-decisive.log`):

```
10:33:26 idle_ms=295249 monitor=On inhibitors=0   <- approaching threshold
10:33:37 idle_ms=305297 monitor=On inhibitors=0   <- 300s threshold crossed
10:34:37 idle_ms=365619 monitor=On inhibitors=0
10:35:07 idle_ms=395776 monitor=On inhibitors=0   <- 396s idle, still On
```

The session was idle for 396 seconds. This is 96 seconds more than the blank
threshold. The session held no inhibitor. The monitor never blanked. This is not
an assumption and not an impression. This is a fault with a known location.

A second measurement was longer, and the operator was not in the room. This
measurement removed all remaining doubt
(`docs/evidence/idle-blank-test.log`):

```
10:47:41 idle_ms=300878 monitor=On inhibitors=0   <- threshold crossed
10:53:22 idle_ms=642244 monitor=On inhibitors=0   <- 642s idle, still On
```

The session was idle for 642 seconds. This is almost 11 minutes, and more than
twice the threshold. The idle counter increased at a constant rate and never
reset. This constant rate is a useful result by itself. It removes phantom input
as a cause. A mouse that drifts, or a device that sends spurious events, is a
second and independent cause of a display that never blanks. To remove a cause
with evidence is as valuable as to find one.

The same session also showed which items were *not* defective:

- **Not the port.** All six steps were present, permitted, and serviceable.
- **Not the GPU.** DPMS set the displays to a low-power state on command, on that
  same graphics card.
- **Not an inhibitor.** The session held no inhibitor for the full measurement.
- **Not the configuration.** `idle-delay` stayed at a correct value of 300s.

The conclusion is precise. The GNOME idle **timers** operate. The monitors stay
on for a known reason. At start, `gsd-power` sets the three X DPMS timers to 0.
The X server then does not blank the monitors. `gsd-power` sends a blank request
only after the screensaver is already active. In the measurement, the idle time
passed `idle-delay` and the DPMS state stayed `On`. "GNOME power management does
not operate on FreeBSD" is not a specific defect.

## The part that you can correct today

To find the root cause in `gsd-power` is upstream work. At the same time, most
users want a more simple function than automatic suspend. They want this:
**set the monitors to a low-power state when I leave my desk. Keep my desktop in
the same condition.**

`screens-off` does this task when you give the command. It does not use the
GNOME idle path at all.

`screens-idle` does the same task after a period with no input. The default
period is 30 minutes. The script reads the Mutter idle time. Mutter already
counts that time correctly. After the limit, the script runs `screens-off`.
An idle inhibitor (flag 8) keeps the monitors on. A browser takes that
inhibitor when it plays media.

The obvious alternative is worse, for this reason. The power button of a monitor
disconnects the DisplayPort link or the HDMI link. The graphics driver then
detects a disconnected monitor. The compositor moves each window to the monitors
that stay connected. Your windows are then in different positions when you come
back. DPMS keeps the link and the display mode. Only the panel goes to a
low-power state. The positions of your windows do not change, and your panels are
not at full brightness for the full night.

Automatic suspend is also the incorrect goal on many desktops. The firmware
supplies the `S3` state if `hw.acpi.supported_sleep_state` contains `S3`. This
does not show that the *resume* operation is correct. The resume operation is the
less reliable half of the sequence, and it is even less reliable with NVIDIA
hardware. On a workstation, display blanking on command gives you the decrease in
power consumption and the protection against screen burn-in. It does not put a
live session at risk on a resume path that you did not test.

## Summary

These tools are useful to a FreeBSD desktop user for these reasons:

- They give the name of the ConsoleKit substitution for logind. No upstream
  document records this substitution.
- They tell you which one of six silent steps is defective. They do not tell you
  which step you suspect.
- They prevent the two measurement errors that give incorrect results.
- They separate "the GNOME port is defective" from "one specific action does not
  operate".
- They give you a tool to blank the monitors. This tool operates in all cases.
