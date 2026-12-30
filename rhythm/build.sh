#!/bin/bash
# Build Rhythm 1.0.0 — native RootHide deb (iphoneos-arm64e, no var/jb prefix).
# Runs on a macOS GitHub Actions runner. Produces
# Rhythm_1.0.0_iphoneos-arm64e.deb in the repository root.
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$(pwd)"
SRC="$ROOT/rhythm"
OUT="$ROOT/Rhythm_1.0.0_iphoneos-arm64e.deb"

SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
echo "SDK: $SDK"
xcodebuild -version

WORK="$(mktemp -d)"
PKG="$WORK/package"
mkdir -p "$PKG/DEBIAN" \
  "$PKG/Library/MobileSubstrate/DynamicLibraries" \
  "$PKG/Library/PreferenceBundles/RhythmPrefs.bundle" \
  "$PKG/Library/PreferenceLoader/Preferences"

CFLAGS="-arch arm64 -arch arm64e -isysroot $SDK -miphoneos-version-min=15.0 -fobjc-arc -O2 -Wall"

# 1) Tweak dylib (injected into SpringBoard only)
# shellcheck disable=SC2086
clang $CFLAGS -dynamiclib -install_name @rpath/Rhythm.dylib \
  -framework UIKit -framework Foundation -framework QuartzCore -framework CoreGraphics \
  "$SRC/Rhythm/Rhythm.m" \
  -o "$PKG/Library/MobileSubstrate/DynamicLibraries/Rhythm.dylib"
cp "$SRC/Rhythm/Rhythm.plist" "$PKG/Library/MobileSubstrate/DynamicLibraries/Rhythm.plist"

# 2) Preference bundle (PSListController subclass registered dynamically,
#    so no private Preferences framework link is needed)
# shellcheck disable=SC2086
clang $CFLAGS -bundle \
  -framework UIKit -framework Foundation -framework CoreGraphics \
  "$SRC/RhythmPrefs/RhythmPrefs.m" \
  -o "$PKG/Library/PreferenceBundles/RhythmPrefs.bundle/RhythmPrefs"
cp "$SRC/RhythmPrefs/Info.plist" "$PKG/Library/PreferenceBundles/RhythmPrefs.bundle/Info.plist"
cp "$SRC/RhythmPrefs/Root.plist" "$PKG/Library/PreferenceBundles/RhythmPrefs.bundle/Root.plist"
cp "$SRC/RhythmPrefsEntry.plist" "$PKG/Library/PreferenceLoader/Preferences/RhythmPrefs.plist"

# 3) Icons generated with python3 stdlib (no binary files in the repo)
python3 - "$PKG/Library/PreferenceBundles/RhythmPrefs.bundle" <<'PYEOF'
import struct, sys, zlib, math, os
outdir = sys.argv[1]
def png(path, size):
    rows = []
    bars = [0.45, 0.8, 1.0, 0.65, 0.9, 0.55, 0.75]
    n = len(bars)
    for y in range(size):
        row = bytearray(b'\x00')
        for x in range(size):
            # rounded-rect background, dark indigo
            r = size * 0.22
            cx = min(max(x, r), size - r); cy = min(max(y, r), size - r)
            inside = (x - cx) ** 2 + (y - cy) ** 2 <= r * r
            if not inside:
                row += bytes((0, 0, 0, 0)); continue
            px = (26, 22, 54, 255)
            slot = size / (n + 1)
            i = int(x / slot) - 0
            idx = min(max(int((x - slot * 0.5) / slot), 0), n - 1)
            bx = slot * (idx + 1)
            bw = slot * 0.42
            bh = bars[idx] * size * 0.62
            if abs(x - bx) < bw / 2 and size * 0.82 - bh < y < size * 0.82:
                t = idx / (n - 1)
                px = (int(0 + 255 * t), int(200 - 155 * t), int(255 - 106 * t), 255)
            row += bytes(px)
        rows.append(bytes(row))
    raw = b''.join(rows)
    def chunk(tag, data):
        c = struct.pack('>I', len(data)) + tag + data
        return c + struct.pack('>I', zlib.crc32(tag + data) & 0xffffffff)
    data = (b'\x89PNG\r\n\x1a\n'
            + chunk(b'IHDR', struct.pack('>IIBBBBB', size, size, 8, 6, 0, 0, 0))
            + chunk(b'IDAT', zlib.compress(raw))
            + chunk(b'IEND', b''))
    with open(path, 'wb') as f:
        f.write(data)
png(os.path.join(outdir, 'icon.png'), 29)
png(os.path.join(outdir, 'icon@2x.png'), 58)
png(os.path.join(outdir, 'icon@3x.png'), 87)
print('icons generated')
PYEOF

# 4) Sign (ad-hoc signature jailbreak loaders expect)
if ! command -v ldid >/dev/null 2>&1; then brew install ldid; fi
ldid -S "$PKG/Library/MobileSubstrate/DynamicLibraries/Rhythm.dylib"
ldid -S "$PKG/Library/PreferenceBundles/RhythmPrefs.bundle/RhythmPrefs"

echo "=== architectures ==="
file "$PKG/Library/MobileSubstrate/DynamicLibraries/Rhythm.dylib"
lipo -info "$PKG/Library/MobileSubstrate/DynamicLibraries/Rhythm.dylib"
file "$PKG/Library/PreferenceBundles/RhythmPrefs.bundle/RhythmPrefs"
lipo -info "$PKG/Library/PreferenceBundles/RhythmPrefs.bundle/RhythmPrefs"

# 5) DEBIAN control + scripts (RootHide: iphoneos-arm64e, /bin/sh shebang)
cat > "$PKG/DEBIAN/control" <<'EOF'
Package: com.suifeng.rhythm
Name: Rhythm 律动
Version: 1.0.0
Architecture: iphoneos-arm64e
Description: 独立音乐律动插件：播放音乐时在屏幕上显示律动动画。设置 → Rhythm 律动，可调任意位置（百分比滑杆/拖动定位）、大小（宽/高/条数）、颜色（跟随封面/预设/自定义RGB/渐变双色）、种类（条形/波浪/圆点/环形/线条/块状），以及不透明度、灵敏度、镜像、暂停显示与显示范围。模拟频谱动画，非真实音频数据。RootHide 原生包，无需转换。
Maintainer: suifeng
Author: suifeng
Section: Tweaks
Depends: mobilesubstrate (>= 0.9.5000), preferenceloader
EOF

cat > "$PKG/DEBIAN/postinst" <<'EOF'
#!/bin/sh
# Refresh Settings so the Rhythm entry appears; user resprings to load tweak.
killall -9 Preferences >/dev/null 2>&1 || true
exit 0
EOF

cat > "$PKG/DEBIAN/prerm" <<'EOF'
#!/bin/sh
killall -9 Preferences >/dev/null 2>&1 || true
exit 0
EOF

chmod 0755 "$PKG/DEBIAN/postinst" "$PKG/DEBIAN/prerm"
chmod 0755 "$PKG/Library/MobileSubstrate/DynamicLibraries/Rhythm.dylib"
chmod 0755 "$PKG/Library/PreferenceBundles/RhythmPrefs.bundle/RhythmPrefs"

# 6) Package
if ! command -v dpkg-deb >/dev/null 2>&1; then brew install dpkg; fi
rm -f "$OUT"
dpkg-deb --root-owner-group --build "$PKG" "$OUT"

echo "=== deb info ==="
dpkg-deb --info "$OUT"
echo "=== deb contents ==="
dpkg-deb --contents "$OUT"
ls -lh "$OUT"
