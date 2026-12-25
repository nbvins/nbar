# nbar

`nbar` is a system status bar for NetBSD, written in POSIX shell. It
displays system and desktop information using `lemonbar(1)`.

## Features

* System and hardware information (CPU, memory, battery, network and
  disk).
* Window manager, current desktop and focused window.
* Configurable fields, colours, font and refresh rate.

## Requirements

* NetBSD
* X11
* [`lemonbar`](https://github.com/LemonBoy/bar)

## Installation

The default installation prefix is `/usr/local`.
```
$ make install
```
To install under a different prefix:
```
$ make install PREFIX=/opt
```

## Configuration

A sample configuration file is installed in
`/usr/local/etc/nbar/bar.rc`.
Copy it to `~/.config/nbar/bar.rc` to customize the bar. 
User configuration takes precedence over the system-wide configuration.

See nbar(1) for available options and configuration settings.

## Screenshot
<img width="1920" height="50" alt="output" src="https://github.com/user-attachments/assets/9a678822-e42b-457d-8a5d-8fd2f8226029" />

## Thanks

Inspired by Gonzalo's [termbar](https://github.com/gonzalo-/termbar) for
OpenBSD.
