#!/bin/bash
# assets/icone.svg → assets/icone-1024.png et assets/AppIcon.icns (rendu natif par NSImage, fond transparent)
set -euo pipefail; cd "$(dirname "$0")/../../assets"; I=../dev/work/AppIcon.iconset; mkdir -p "$I"
cat > ../dev/work/svg.swift <<'S'
import AppKit
let a = CommandLine.arguments, n = Int(a[3])!, i = NSImage(contentsOfFile: a[1])!
let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: r); NSGraphicsContext.current!.imageInterpolation = .high
i.draw(in: NSRect(x: 0, y: 0, width: n, height: n)); try! r.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[2]))
S
swiftc -O ../dev/work/svg.swift -o ../dev/work/build/svg; V=../dev/work/build/svg
"$V" icone.svg icone-1024.png 1024
for t in 16 32 128 256 512; do "$V" icone.svg "$I/icon_${t}x$t.png" $t; "$V" icone.svg "$I/icon_${t}x$t@2x.png" $((t*2)); done
iconutil -c icns "$I" -o AppIcon.icns; ls
