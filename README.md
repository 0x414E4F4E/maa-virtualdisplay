# maa-virtualdisplay

Virtual display to keep PlayCover alive on headless Macs.

## Usage

### Build

```shell
swiftc -O -wmo -swift-version 6 virtualdisplay.swift -o maa-virtualdisplay
```

### Install

```shell
sudo cp maa-virtualdisplay /usr/local/bin
```

### Run at Startup

```shell
cp me.unterhund.virtualdisplay.plist ~/Library/LaunchAgents
```

### Debug

Install `virtualdisplay.mobileconfig`.

```shell
log stream --level debug --predicate 'subsystem == "me.unterhund.virtualdisplay"'
```

## License

This project is distributed under [AGPL-3.0](LICENSE) license.
